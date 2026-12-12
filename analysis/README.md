# Chicago routine food inspections

This package contains the methods, inference and scheduling sections for Abbas Naqvi and Rithika Saravanan. Start with the five-page report and the speaker notes. The third figure in the report uses every slot through 100. The presentation samples that curve every five slots for readability.

## Recording plan

Abbas covers slides 1–6 in about 5 minutes 10 seconds. Rithika covers slides 7–11 in about 5 minutes 35 seconds. That leaves about nine minutes for the introduction, Eva’s data and EDA, Ghina’s conclusion, and transitions. The opening question can follow Eva’s final plot. All slides have speaker notes and source references.

- [Google Slides](https://docs.google.com/presentation/d/1POWfG_djCWQlDk758bMYguEJHqrrMweM6NzSw0tunAY/edit)
- [Google Sheets chart data](https://docs.google.com/spreadsheets/d/17vswxQW0RnebIk_zqeV37oIV1adUMtSgcq9RNKYiybQ/edit)
- The presentation folder contains a portable PowerPoint with editable charts and notes plus a recording guide. Both Google files inherit their existing folder access. The local copy works independently.

## Reproducing the results

From the repository root that contains run_analysis.R, run the following in a terminal.

```sh
Rscript run_analysis.R
```

From RStudio, open that folder as a project and run `source("run_analysis.R")`. Only standard R and its bundled splines package are required. The scripts were tested in R 4.6.0 through WebR. The driver checks cohort sizes, the selected model, held-out discrimination, policy differences and first-record coverage. It writes to results and figures. PDF figures work on a headless system. When a PNG device is available the same code also renders PNGs. The supplied PNGs are high-resolution copies of the generated PDF figures.

The input is Eva’s unchanged [food_clean.csv](https://github.com/eva163x/well-contamination/blob/6fce45593c70ba28787b964cc9965a22529421d5/data/food_clean.csv). Its SHA-256 is `c2ce094fa8a8175f98603738838ab670a8c488ec765dd8ceafa8d7683a35b838`. Eva’s [original wrangling and EDA](https://github.com/eva163x/well-contamination/blob/6fce45593c70ba28787b964cc9965a22529421d5/sta325-project-scratch.qmd) and the City’s [source data](https://github.com/Chicago/food-inspections-evaluation/tree/master/DATA) document the upstream work. This workflow starts from the cleaned CSV and needs no new data downloads.

## What each script does

- 01_model.R reconstructs age and wait as of the first of each month, checks date order, fits 13 models, selects by paired validation loss, estimates separate time curves, and saves the final model and predictions. The natural spline grid is fixed in the file. Known waits are capped at 24 months. The first and additional critical counts come from the same underlying predictor.
- 02_scheduling.R compares the three main rules and two alternative treatments of ties or missing history. One row per eligible license per month enters each rule. The ranking keys exclude outcomes. A tie group sharing the last places receives its exact fractional selection probability. The seed is 3252026 for 2,000 paired license bootstrap draws.
- 03_figures.R draws probability, calibration, cumulative yield and monthly comparison figures. The first three are used in the report.
- 04_coverage.R performs a secondary comparison. Each month, round the share of visits missing history times 100 to set the reserved count. The model ranks separately within the two pools. Both comparison rules randomly allocate the protected slots among unknown histories, and use their usual order in the remaining pool. The fixed allocation is illustrative.

## Files the group can reuse

- modeling-scheduling.qmd contains the editable report section with relative figure paths. Its numbers describe this exact release. Recheck them if the data change. In a combined Quarto report, keep one YAML header and renumber the three figure references to follow Eva’s. The supplied PDF and DOCX have a controlled five-page layout. Pagination can change under a different report template.
- results/validation.csv shows all 13 candidate fits, while final_coefficients.csv and inference_coefficients.csv give the two different models. The final fit is saved in ranking_model.rds. A saved model expects the transformed predictors defined by 01_model.R.
- results/risk_differences.csv, wald.csv, time_support.csv and time_curves.csv give the adjusted comparisons, tests, count support and 95% pointwise bands. ranking_profiles.csv gives the simpler model’s estimates.
- results/test_predictions.csv contains one probability per eligible inspection ID. Join this file by ID, never row position. test_exclusions.csv explains the other seven test visits. Results for repeated licenses remain in time order.
- results/queues.csv and rank_audit.csv provide the inputs, scores, ties and selections. The recorded outcome in each audit file is for evaluation only. monthly_100.csv and yield_curve.csv include the two sensitivity rules. paired_intervals.csv gives the primary comparisons and uncertainty. coverage_sensitivity.csv contains the protected-slot results.
- The modeling and scheduling sections go between Eva’s data discussion and Ghina’s conclusion. The standalone report covers those two sections only.

## Interpretation

The observed visits act as a proxy for eligible establishments. We lack the full contemporaneous due list, appointment constraints and observations at alternative dates. The test evaluates ordering under a fixed budget. It cannot establish actual days saved, changes in compliance, or illness prevention. The missing-history allocation is exploratory. A pilot needs a current eligible list, identical mandatory deadlines and a monitored comparison with prior critical first.

The [City’s original evaluation](https://chicago.github.io/food-inspections-evaluation/) and [Singh and colleagues’ analysis](https://conference2022.eaamo.org/papers/singh-5.pdf) supply context. The reported coefficients and test scores come from the accompanying R scripts.
