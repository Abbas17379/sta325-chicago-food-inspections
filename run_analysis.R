# Run from the folder containing this file with Rscript run_analysis.R
for (step in c("01_model", "02_scheduling", "03_figures", "04_coverage")) {
  message("Running ", step)
  source(file.path("analysis", paste0(step, ".R")), local = new.env(parent=globalenv()))
}
metrics <- read.csv("results/test_metrics.csv")
v <- read.csv("results/validation.csv")
effect <- read.csv("results/paired_intervals.csv")
cover <- read.csv("results/coverage_sensitivity.csv")
stopifnot(nrow(v)==13, sum(v$selected)==1, v$df[v$selected]==0,
          metrics$n[1]==4429, metrics$events[1]==664, abs(metrics$auc[1]-.601425)<1e-5,
          abs(effect$estimate[4]-.945055)<1e-5,abs(effect$estimate[5]-11.83333)<1e-4,
          sum(cover$reserved)==111, sum(cover$model_unknown_hits)==20)
print(effect)
message("Checks passed. See results/ and figures/ for output.")
