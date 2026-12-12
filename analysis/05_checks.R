# Supplemental checks only. Called in the environment of 01_model.R.
# The fitted coefficients, original 13-candidate selection and test rankings stay fixed.
stopifnot(nrow(valid) == 4313L, max(valid$month) < min(test$month))
validate_at_100 <- function(p, y=valid$critical, month=valid$month) {
  by_month <- split(seq_along(p),month)
  vapply(by_month, function(idx) {
    s <- p[idx]
    hit <- y[idx]
    cutoff <- sort(s,decreasing=TRUE)[100L]
    sum(hit[s>cutoff]) + (100-sum(s>cutoff))*mean(hit[s==cutoff])
  }, numeric(1))
}
# Reconstruct fitted probabilities directly, avoiding roundoff for ties.
base_val <- score(fit_model(train,0,FALSE),valid)
base_loss <- logloss(valid$critical,base_val)
validation_check <- function(label,p) {
  ll <- logloss(valid$critical,p)
  data.frame(model=label,loss=mean(ll),difference=mean(ll-base_loss),
             se=cluster_se(ll-base_loss,valid$License),
             positive_per_100=mean(validate_at_100(p)))
}
# Alternative shapes for the same age and prior-count terms. Training knots only.
varfit <- function(rhs) {
  model <- glm(reformulate(rhs,"critical"),data=train,family=binomial())
  as.numeric(predict(model,valid,type="response"))
}
checks <- rbind(validation_check("Original logistic",base_val),
                validation_check("Flexible age",varfit(c(setdiff(common,'age5'),'ns(age5, df=3)'))),
                validation_check("Untransformed counts",varfit(c(setdiff(common,c('serious','minor')),
                                                               'pastSerious','pastMinor'))),
                validation_check("Shared six-df wait",score(fit_model(train,6,FALSE),valid)),
                validation_check("Three-df curves by history",score(fit_model(train,3,TRUE),valid)))
save_table(checks,"form_checks")
print(checks)
# Recheck the same interaction and the 12-month risk difference over a range of flexibility.
shape <- do.call(rbind,lapply(1:6,function(j){
  f <- fit_model(dev,j,TRUE)
  ids <- grep(":",names(coef(f)))
  v <- cluster_cov(f,dev$License)
  beta <- coef(f)[ids]
  chisq <- drop(crossprod(beta,solve(v[ids,ids,drop=FALSE],beta)))
  cmp <- contrast(f,12,1,12,0)
  data.frame(df=j,interaction_p=pchisq(chisq,j,lower.tail=FALSE),
             difference=cmp$difference,low=cmp$low,high=cmp$high)
}))
save_table(shape,"time_sensitivity")
print(shape)
# Leave one license out at a time for the five largest individual Cook distances.
# Findings are retained in the reported fits. All comparisons below are on development profiles.
cd <- cooks.distance(final)
top <- head(unique(dev$License[order(cd,decreasing=TRUE)]),5L)
ref <- score(final,dev)
influence <- do.call(rbind,lapply(top,function(lic){
  small <- fit_model(dev[dev$License!=lic,],0,FALSE)
  change <- abs(score(small,dev)-ref)
  data.frame(license=lic,cook_max=max(cd[dev$License==lic]),
             mean_change=mean(change),max_change=max(change))
}))
save_table(influence,"influence_check")
print(influence)
# Export development-only rows to reproduce the extra classifier comparisons.
# The original 2014 test outcomes do not enter this file.
full <- design(research,dev)[,-1,drop=FALSE]
colnames(full) <- make.names(colnames(full),unique=TRUE)
hold <- data.frame(split=dev$split, month=dev$month, license=dev$License, y=dev$critical,
                   gap=ifelse(is.na(dev$gap),12,dev$gap), full)
stopifnot(nrow(hold)==13793L,all(is.finite(full)),all(hold$split %in% c("train","valid")))
save_table(hold,"development_design")
