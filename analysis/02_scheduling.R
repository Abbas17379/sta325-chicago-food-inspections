# Run after 01_model.R. Compare frozen rules in each of six retrospective queues.
q <- read.csv("results/queues.csv")
stopifnot(!anyDuplicated(q[c("License","month")]),nrow(q)==4429)
q$license_index <- match(q$License, unique(q$License))
n_id <- max(q$license_index)
# A known wait is more informative than an imputed wait. Break ties at random,
# taking the exact expectation over tied rows at the capacity boundary.
wait <- ifelse(q$history_missing == 1,-1,q$gap)
rules <- list(model=q$probability, previous=26*q$prior+wait, longest=wait,
              prior_lottery=q$prior, unknown_first=ifelse(q$history_missing==1,25,wait))
months <- sort(unique(q$month))
make_order <- function(scores, month) {
  rows <- which(q$month == month)
  rows <- rows[order(scores[rows],decreasing=TRUE)]
  score <- scores[rows]
  # Equal scores share a rank block. No outcome enters the sorting key.
  starts <- c(1L,which(diff(score)!=0)+1L)
  list(rows=rows,starts=starts,block=cumsum(seq_along(rows) %in% starts),
       size=diff(c(starts,length(rows)+1L)))
}
queues <- lapply(rules, function(s) lapply(months, function(m) make_order(s,m)))
# Average over all fair orderings within each tie block.
curve <- function(queue, capacity, y=q$critical) {
  r <- queue$rows
  totals <- c(0,cumsum(y[r]))
  begin <- queue$starts - 1L
  end <- begin + queue$size
  block <- queue$block[capacity]
  frac <- (capacity - begin[block])/queue$size[block]
  (1-frac)*totals[begin[block]+1L] + frac*totals[end[block]+1L]
}
capacities <- 1:150
values <- lapply(queues,function(rule) sapply(rule,curve,capacity=capacities))
averages <- sapply(values,rowMeans)
write.csv(data.frame(slots=capacities,averages),"results/yield_curve.csv",row.names=FALSE)
monthly <- data.frame(month=months,sapply(values,function(x) x[100,]))
print(monthly)
write.csv(monthly,"results/monthly_100.csv",row.names=FALSE)
print(averages[c(25,50,100,150),])
# Save selection probabilities and rank ranges rather than using outcomes to settle ties.
audit <- q[c("Inspection_ID","License","month","critical","probability","history_missing")]
for (method in names(queues)[1:3]) {
  lo <- hi <- numeric(nrow(q))
  for (queue in queues[[method]]) {
    lo[queue$rows] <- queue$starts[queue$block]
    hi[queue$rows] <- lo[queue$rows]+queue$size[queue$block]-1L
  }
  audit[[paste0(method,"_first_rank")]] <- lo
  audit[[paste0(method,"_last_rank")]] <- hi
  audit[[paste0(method,"_top100_weight")]] <- pmin(1,pmax(0,(101-lo)/(hi-lo+1)))
}
write.csv(audit,"results/rank_audit.csv",row.names=FALSE)
for (j in 1:3) {
  w <- audit[[paste0(names(queues)[j],"_top100_weight")]]
  stopifnot(all(abs(tapply(w,q$month,sum)-100)<1e-7),
            abs(sum(w*q$critical)/6-averages[100,j])<1e-7)
}
# Resample test licenses jointly across months. Frequencies replicate rows in every
# queue where the license appears. This preserves paired comparisons and the fixed
# 100-slot budget. Cluster scores are computed for the already fitted model.
bootstrap_yield <- function(queue, freq, k=100L) {
  r <- queue$rows
  weight <- freq[q$license_index[r]]
  n <- c(0,cumsum(weight))
  hits <- c(0,cumsum(weight*q$critical[r]))
  crossing <- which(n >= k)[1L]-1L
  g <- queue$block[crossing]
  left <- queue$starts[g]
  right <- left+queue$size[g]
  hits[left]+(k-n[left])*(hits[right]-hits[left])/(n[right]-n[left])
}
set.seed(3252026)
B <- 2000L
boot <- matrix(NA_real_,B,3L,dimnames=list(NULL,names(queues)[1:3]))
for (i in seq_len(B)) {
  freq <- tabulate(sample.int(n_id, n_id, replace=TRUE), nbins=n_id)
  for (j in 1:3) {
    boot[i,j] <- mean(vapply(queues[[j]],bootstrap_yield,numeric(1),freq=freq))
  }
}
pair <- function(x) c(x[1:3],model_minus_previous=unname(x[1]-x[2]),
                      model_minus_longest=unname(x[1]-x[3]))
ci <- t(apply(apply(boot,1,pair),1,quantile,probs=c(.025,.975)))
results <- data.frame(comparison=rownames(ci),estimate=pair(averages[100,]),low=ci[,1],high=ci[,2])
write.csv(results,"results/paired_intervals.csv",row.names=FALSE)
print(results)
# Check the operational consequences for the no-history group. Also compare the
# number of cases selected by both policies, and calculate the mean predicted yield.
coverage <- sapply(audit[grepl("top100_weight",names(audit))],function(w)
  c(slots=sum(w),unknown=sum(w*q$history_missing),previous=sum(w*q$prior),
    expected=sum(w*q$probability),recorded=sum(w*q$critical)))
write.csv(data.frame(measure=rownames(coverage),coverage),"results/coverage.csv",row.names=FALSE)
print(coverage)
