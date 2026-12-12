# Which 100 food inspections should Chicago prioritize?

This STA 325 project asks which establishments the Chicago Department of Public Health should visit first when it has 100 priority slots. We compare three scheduling rules on the same six monthly lists of routine inspections from July through December 2014.

The team switched from well contamination to food inspections. The original repository and RStudio project still use the earlier name.

## Project files

| Material | View on GitHub | Editable files |
| --- | --- | --- |
| Modeling and scheduling slides | [11-slide PDF](presentation/Chicago_Inspections.pdf) | [PowerPoint with speaker notes](presentation/Chicago_Inspections.pptx) · [Google Slides](https://docs.google.com/presentation/d/1POWfG_djCWQlDk758bMYguEJHqrrMweM6NzSw0tunAY/edit) |
| Methods and results | [Five-page PDF](report/Chicago_Report.pdf) | [Word](report/Chicago_Report.docx) · [Quarto](modeling-scheduling.qmd) |
| Recording script and questions | [Rehearsal guide](presentation/Chicago_Rehearsal.pdf) | [Word](presentation/Chicago_Rehearsal.docx) |
| Chart data | [Figures](figures/) · [Results](results/) | [Excel](presentation/Chicago_Chart_Data.xlsx) · [Google Sheets](https://docs.google.com/spreadsheets/d/17vswxQW0RnebIk_zqeV37oIV1adUMtSgcq9RNKYiybQ/edit) |
| Data and exploration | [Eva’s data preparation and EDA](sta325-project-scratch.qmd) | [Cleaned CSV](data/food_clean.csv) |
| R analysis | [Run instructions and file guide](analysis/README.md) | [Run all steps](run_analysis.R) · [Individual scripts](analysis/) |

[Download the modeling and scheduling package](downloads/Chicago_STA325.zip?raw=true) for the report, PowerPoint, rehearsal guide, cleaned data, scripts, fitted model and results. The PDFs above open directly on GitHub. Google editing access depends on the team’s sharing settings.

## What the comparison showed

We counted visits with at least one recorded critical violation. Each visit counts once, even if the inspector recorded multiple critical violations.

| Scheduling rule | Mean positive visits in the first 25 | First 50 | First 100 |
| --- | ---: | ---: | ---: |
| Highest predicted probability | 8.0 | 12.7 | 22.3 |
| Prior critical finding first | 6.0 | 12.1 | 21.4 |
| Longest known wait first | 3.2 | 5.0 | 10.5 |

The model reached an estimated 11.83 more positive visits per 100 than longest wait first, with a 95% interval of 7.27 to 15.24. Its advantage over prior critical first was 0.95 visits, with a 95% interval of −1.94 to 4.44. Either of those two rules could perform better.

![Mean number of visits with a critical finding among the first 1 to 100 slots per month, July to December 2014](figures/yield.png)

Both rules that used waiting time put unknown waits last. Neither allocated any of the 600 priority slots to licenses without a recorded history. In an exploratory comparison, we reserved slots in proportion to that group’s monthly share. The model then averaged 22.7 positive visits per 100 and prior critical first averaged 22.4. We recommend testing both approaches under the same deadlines and coverage requirements.

These historical records cover establishments actually inspected. A pilot with current eligibility lists would be needed to measure what happens when appointment dates change.

## Reproduce the analysis

From the repository root, run the following command with R installed.

```sh
Rscript run_analysis.R
```

The analysis uses standard R and its bundled splines package. It starts from the cleaned CSV and regenerates the fitted results and graphics. See the [analysis guide](analysis/README.md) for details.

1. [Model fitting and inference](analysis/01_model.R) compares 13 specifications using later validation visits and estimates how the previous finding relates to risk over time.
2. [Scheduling](analysis/02_scheduling.R) ranks held-out visits and uses 2,000 paired bootstrap samples to quantify uncertainty.
3. [Figures](analysis/03_figures.R) plots the time curves, calibration, cumulative results and monthly comparisons.
4. [Coverage](analysis/04_coverage.R) examines protected slots for licenses with no recorded history.

The [validation table](results/validation.csv), [paired differences](results/paired_intervals.csv), [inspection-level rankings](results/rank_audit.csv) and [protected-slot comparison](results/coverage_sensitivity.csv) contain the underlying results.

## Team and sources

Abbas Naqvi, Rithika Saravanan, Eva Agarwal and Ghina Mohammad.

[City of Chicago source data](https://github.com/Chicago/food-inspections-evaluation/tree/master/DATA) · [Original scheduling evaluation](https://chicago.github.io/food-inspections-evaluation/) · [Team repository](https://github.com/eva163x/well-contamination)
