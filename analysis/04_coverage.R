# Exploratory sensitivity. Run after the scheduling analysis.
# Keep the 100 places fixed, with separate pools proportional to monthly presence.
a <- read.csv("results/rank_audit.csv")
d <- read.csv("results/queues.csv")
stopifnot(identical(a$Inspection_ID, d$Inspection_ID))
d$wait <- ifelse(d$history_missing == 1,-1,d$gap)
d$previous <- d$prior*26 + d$wait
weighted_hits <- function(y,s,k){
  stopifnot(k>0,k<=length(s))
  cut <- sort(s,decreasing=TRUE)[k]
  sum(y[s>cut])+(k-sum(s>cut))*mean(y[s==cut])
}
by_month <- lapply(split(seq_len(nrow(d)),d$month),function(i){
  f <- d[i,]
  missing <- f$history_missing == 1
  k <- round(100*mean(missing))
  split_score <- function(score) {
    weighted_hits(f$critical[missing],score[missing],k) +
      weighted_hits(f$critical[!missing],score[!missing],100-k)
  }
  data.frame(month=f$month[1], n=nrow(f), unknown=sum(missing),
     unknown_critical=sum(f$critical[missing]), model_unknown=sum(a$model_top100_weight[i]*missing),
     model_unknown_hits=sum(a$model_top100_weight[i]*missing*f$critical),
     reserved=k,model=split_score(f$probability),previous=split_score(f$previous),longest=split_score(f$wait))
})
sensitivity <- do.call(rbind,by_month)
print(sensitivity)
print(colMeans(sensitivity[-1]))
write.csv(sensitivity,"results/coverage_sensitivity.csv",row.names=FALSE)
