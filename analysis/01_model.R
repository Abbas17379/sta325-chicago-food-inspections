# Run from the project root. Only base R and the recommended splines package are used.
library(splines)
dir.create("results", showWarnings = FALSE)
save_table <- function(x, name) {
  write.csv(x, file.path("results", paste0(name, ".csv")), row.names = FALSE)
}
food <- read.csv("data/food_clean.csv", stringsAsFactors = FALSE)
food$Inspection_Date <- as.Date(food$Inspection_Date)
food <- food[order(food$License, food$Inspection_Date, food$Inspection_ID), ]
stopifnot(nrow(food) == 23551, !anyDuplicated(food$Inspection_ID),
          !anyDuplicated(food[c("License", "Inspection_Date")]),
          all(food$critical == (food$criticalCount > 0)),
          all(is.na(food$months_since_last) == (food$no_history == 1)),
          all(food$prior_critical == (food$pastCritical > 0)))
food$month <- as.Date(format(food$Inspection_Date, "%Y-%m-01"))
# Reconstruct age and elapsed time at the opening of the monthly queue.
# Earlier visits from the burn-in year are usable as history. A time of 24 is top-coded.
elapsed <- as.integer(food$Inspection_Date - food$month)
last_day <- c(as.Date(NA), head(food$Inspection_Date, -1))
same_license <- c(FALSE, diff(food$License) == 0)
last_day[!same_license] <- as.Date(NA)
age_days <- round(365 * food$license_age) - elapsed
food$eligibility <- ifelse(duplicated(food[c("License", "month")]), "repeat in month",
                          ifelse(age_days < 0, "license age starts after cutoff", "eligible"))
food$age <- age_days / 365
food$gap <- pmin(24, as.numeric(food$month - last_day) * 12 / 365)
food$gap[food$no_history == 1] <- NA
save_table(as.data.frame(table(food$split, food$eligibility,
                               dnn = c("period","eligibility"))), "inclusion")
d <- subset(food, eligibility == "eligible" & split != "burn-in")
stopifnot(all(is.na(d$gap) == (d$no_history == 1)), all(d$gap > 0, na.rm = TRUE))
# Check every modeled row against the preceding license record. A few
# excluded rows have city history outside the filtered retail extract.
in_model <- food$eligibility == "eligible" & food$split != "burn-in"
prev_count <- c(0,head(food$criticalCount,-1))
prev_count[!same_license] <- 0
stopifnot(all(d$no_history == !same_license[in_model]),
          all(d$pastCritical == prev_count[in_model]),
          all(last_day[in_model & same_license] < food$month[in_model & same_license]),
          !anyDuplicated(d[c("License","month")]))
d$facility <- factor(d$facility, c("Restaurant","Grocery store","Other"))
d$risk <- factor(d$risk, c("High","Medium","Low"))
d$extra <- pmax(d$pastCritical - 1, 0)
d$age5 <- d$age - 5
d$serious <- log1p(d$pastSerious)
d$minor <- log1p(d$pastMinor)
train <- subset(d, split == "train")
valid <- subset(d, split == "valid")
dev <- subset(d, split != "test")
test <- subset(d, split == "test")
stopifnot(max(train$Inspection_Date) < min(valid$Inspection_Date),
          max(valid$Inspection_Date) < min(test$Inspection_Date))
# All history-dependent inputs are zero in the no-history stratum after centering.
common <- c("facility", "risk", "age5", "pastFail", "prior_critical", "extra",
            "serious", "minor", "no_history")
# Each knot grid is fixed before fitting. The 3-df curve is the planned inference model.
grids <- list(NULL, c(11), c(9,13), c(6,10,14), c(5,8,11,15), c(4,7,10,13,17))
basis <- function(gap, df) {
  gap[is.na(gap)] <- 12
  if (df == 1) return(matrix((gap - 12)/6, ncol = 1))
  b <- ns(gap, knots = grids[[df]], Boundary.knots = c(0,24))
  sweep(b, 2, as.numeric(predict(b,12)), "-")
}
with_time <- function(dat, df) {
  if (df > 0) {
    b <- basis(dat$gap,df)
    for (j in seq_len(df)) dat[[paste0("t",j)]] <- b[,j]
  }
  dat
}
fit_model <- function(dat, df, interaction) {
  terms <- common
  if (df > 0) {
    time_names <- paste0("t",seq_len(df))
    terms <- c(terms,time_names)
    if (interaction) terms <- c(terms,paste0("prior_critical:",time_names))
  }
  fit <- glm(reformulate(terms,"critical"), family = binomial(),
             data = with_time(dat,df), x = TRUE)
  stopifnot(fit$converged, !anyNA(coef(fit)), length(fit$y) == nrow(dat))
  fit$time_df <- df
  fit
}
score <- function(fit, dat) {
  as.numeric(predict(fit, with_time(dat,fit$time_df), type = "response"))
}
logloss <- function(y,p) -ifelse(y == 1, log(p), log1p(-p))
auc <- function(y,p) {
  n1 <- sum(y)
  (sum(rank(p)[y == 1]) - n1*(n1+1)/2)/(n1*(length(y)-n1))
}
# Compare the losses observation by observation, allowing dependence by license.
cluster_se <- function(x, id) {
  u <- rowsum(x - mean(x), id, reorder = FALSE)
  sqrt(sum(u^2) * nrow(u)/(nrow(u)-1))/length(x)
}
spec <- data.frame(df = c(0, rep(1:6,each = 2)),
                   interaction = c(FALSE,rep(c(FALSE,TRUE),6)))
losses <- matrix(NA_real_,nrow(valid),nrow(spec))
for (i in seq_len(nrow(spec))) {
  f <- fit_model(train, spec$df[i],spec$interaction[i])
  p <- score(f,valid)
  losses[,i] <- logloss(valid$critical,p)
  spec$n_par[i] <- length(coef(f))
  spec$auc[i] <- auc(valid$critical,p)
}
spec$logloss <- colMeans(losses)
best <- which.min(spec$logloss)
spec$delta <- spec$logloss - spec$logloss[best]
spec$paired_se <- apply(losses,2,function(x) cluster_se(x-losses[,best],valid$License))
# Prefer the fewest parameters within one paired SE of the minimum.
shortlist <- which(spec$delta <= spec$paired_se)
pick <- shortlist[order(spec$n_par[shortlist],spec$logloss[shortlist])][1]
spec$selected <- seq_len(nrow(spec)) == pick
save_table(spec,"validation")
print(spec)
final <- fit_model(dev,spec$df[pick],spec$interaction[pick])
research <- fit_model(dev,3,TRUE)
# Cluster sandwich covariance with one score contribution per license.
cluster_cov <- function(fit,id) {
  x <- fit$x
  u <- rowsum(x * (fit$y - fitted(fit)),id,reorder = FALSE)
  bread <- vcov(fit)
  adj <- nrow(u)/(nrow(u)-1) * (nrow(x)-1)/(nrow(x)-ncol(x))
  adj * bread %*% crossprod(u) %*% bread
}
coef_table <- function(fit) {
  se <- sqrt(diag(cluster_cov(fit,dev$License)))
  data.frame(term = names(coef(fit)),estimate = coef(fit),se = se,
             low = coef(fit)-1.96*se, high = coef(fit)+1.96*se)
}
save_table(coef_table(final),"final_coefficients")
save_table(coef_table(research),"inference_coefficients")
V <- cluster_cov(research,dev$License)
b <- coef(research)
# In a 3-df natural spline, departures from linearity span two dimensions.
# Project fitted values onto contrasts orthogonal to the straight-line time trend.
B <- basis(0:24,3)
constraints <- t(qr.Q(qr(B))[,1:3]) %*% (B - qr.fitted(qr(cbind(1,0:24)),B))
nonlinear <- t(svd(constraints)$v[,1:2])
map <- diag(length(b))
main <- map[match(paste0("t",1:3),names(b)),,drop=FALSE]
interaction <- map[match(paste0("prior_critical:t",1:3),names(b)),,drop=FALSE]
wald <- function(label,L) {
  effect <- L %*% b
  stat <- drop(crossprod(effect,solve(L %*% V %*% t(L),effect)))
  data.frame(hypothesis = label,chi_square = stat,df = nrow(L),
             p = pchisq(stat,nrow(L),lower.tail=FALSE))
}
tests <- rbind(wald("Different time shapes on log odds", interaction),
               wald("Nonlinearity in either history group",rbind(nonlinear %*% main,
                                                                  nonlinear %*% interaction)),
               wald("Any elapsed time contribution",rbind(main,interaction)))
print(tests)
save_table(tests,"wald")
# Two matched profiles: same high-risk restaurant, 5-year license, 3 minor
# findings, no serious findings and no prior outright failure. Only C and time vary.
profiles <- expand.grid(gap = seq(3,18,by=.25),prior_critical = 0:1)
profiles$facility <- "Restaurant"
profiles$risk <- "High"
profiles$age5 <- profiles$extra <- profiles$pastFail <- profiles$no_history <- 0
profiles$minor <- log(4)
profiles$serious <- 0
design <- function(fit,newdata) {
  model.matrix(delete.response(terms(fit)),with_time(newdata,fit$time_df),
               contrasts.arg=fit$contrasts,xlev=fit$xlevels)
}
curve <- function(fit) {
  x <- design(fit,profiles)
  z <- drop(x %*% coef(fit))
  se <- sqrt(rowSums((x %*% cluster_cov(fit,dev$License))*x))
  data.frame(profiles[c("gap","prior_critical")],p=plogis(z),
             low=plogis(z-1.96*se),high=plogis(z+1.96*se))
}
curves <- curve(research)
save_table(curves,"time_curves")
save_table(curve(final),"ranking_profiles")
print(curves[curves$gap %in% c(3,6,9,12,15,18),])
contrast <- function(fit, first_month, first_prior, second_month, second_prior) {
  x <- design(fit,profiles)
  a <- which(profiles$gap == first_month & profiles$prior_critical == first_prior)
  z <- which(profiles$gap == second_month & profiles$prior_critical == second_prior)
  p <- plogis(drop(x %*% coef(fit)))
  grad <- p[a]*(1-p[a])*x[a,] - p[z]*(1-p[z])*x[z,]
  se <- sqrt(drop(grad %*% cluster_cov(fit,dev$License) %*% grad))
  diff <- p[a]-p[z]
  data.frame(first_month,first_prior,second_month,second_prior,p1=p[a],p2=p[z],
             difference=diff,low=diff-1.96*se,high=diff+1.96*se)
}
diffs <- rbind(contrast(research,12,1,6,1),contrast(research,12,0,6,0),
               contrast(research,6,1,12,0),contrast(research,12,1,12,0),
               contrast(final,6,1,12,0))
diffs$model <- c(rep("inference",4),"ranking")
save_table(diffs,"risk_differences")
print(diffs)
support <- with(subset(dev,no_history==0),table(cut(gap,c(0,3,6,9,12,15,18,25),right=FALSE),prior_critical))
save_table(as.data.frame(support),"time_support")
# Diagnostics and predictions on later observations, with no further fitting for deployment.
test$p <- score(final,test)
stopifnot(all(is.finite(test$p)),all(test$p>0 & test$p<1))
lp <- qlogis(test$p)
cal <- glm(critical ~ lp, data=test, family=binomial(), x=TRUE)
cal_se <- sqrt(diag(cluster_cov(cal,test$License)))
metrics <- function(y,p) data.frame(n=length(y),events=sum(y),observed=mean(y),
                      predicted=mean(p),brier=mean((p-y)^2),loss=mean(logloss(y,p)),auc=auc(y,p))
diag_table <- rbind(metrics(test$critical,test$p),
                    metrics(test$critical,rep(mean(dev$critical),nrow(test))))
diag_table$method <- c("selected","development prevalence")
save_table(diag_table,"test_metrics")
print(diag_table)
save_table(data.frame(term=names(coef(cal)),estimate=coef(cal),se=cal_se),"calibration_fit")
test$group <- cut(rank(test$p,ties.method="average")/nrow(test),seq(0,1,.1),include.lowest=TRUE,labels=FALSE)
by_group <- function(v) do.call(rbind,lapply(split(test,v),function(q) metrics(q$critical,q$p)))
deciles <- by_group(test$group)
save_table(cbind(decile=rownames(deciles),deciles),"calibration_deciles")
months <- by_group(test$month)
save_table(cbind(month=rownames(months),months),"month_metrics")
save_table(data.frame(inspection_id=test$Inspection_ID, probability=test$p),"test_predictions")
save_table(data.frame(Inspection_ID=test$Inspection_ID,License=test$License,
                       month=test$month,critical=test$critical,prior=test$prior_critical,
                       history_missing=test$no_history,gap=test$gap,probability=test$p),"queues")
save_table(data.frame(period=c("train","validation","test"),n=c(nrow(train),nrow(valid),nrow(test)),
                       events=c(sum(train$critical),sum(valid$critical),sum(test$critical))),"cohorts")
save_table(subset(food,split=="test" & eligibility!="eligible",
                  select=c(Inspection_ID,License,month,eligibility)), "test_exclusions")
# Keep the saved model portable. Its terms use only precomputed columns.
# Avoid serializing the analysis environment, which also holds held-out records.
attr(final$terms, ".Environment") <- baseenv()
attr(final$formula, ".Environment") <- baseenv()
attr(attr(final$model, "terms"), ".Environment") <- baseenv()
saveRDS(final, "results/ranking_model.rds")
restored <- readRDS("results/ranking_model.rds")
stopifnot(max(abs(score(restored, test) - test$p)) < 1e-10)

# Post-selection model checks. These do not change the fitted rankings.
source("analysis/05_checks.R", local=TRUE)
