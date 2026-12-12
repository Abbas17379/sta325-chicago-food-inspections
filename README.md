# Which 100 food inspections should Chicago prioritize?

This STA 325 project asks which establishments the Chicago Department of Public Health should visit first when it has 100 priority slots. We compare three scheduling rules on the same six monthly lists of routine inspections from July through December 2014.

## Final team files

[Download the complete package](final/Chicago_Final_Package.zip?raw=true) with the report, presentation, timed guide and four individual slide and script pairs.

| Material | View | Editable copy |
| --- | --- | --- |
| Full report | [Nine-page PDF](final/Chicago_Final_Report.pdf) | [Word](final/Chicago_Final_Report.docx?raw=true) |
| Team presentation | [22-slide PDF](final/Chicago_Slides.pdf) | [PowerPoint with speaker notes](final/Chicago_Slides.pptx?raw=true) |
| Timed speaker notes | [Recording guide](final/Chicago_Recording_Guide.pdf) | [Individual recording folders](final/recording/) |

## Recording order

Each script starts at 0:00 on its own clock. The targets add up to 19 minutes, leaving a minute for transitions. Record the slides full screen, read the paragraphs and keep the handoff at the end of each section.

| Speaker | Slides | Section | Target | Files |
| --- | --- | --- | ---: | --- |
| Eva | 1–9 | Introduction, data and exploratory analysis | 6:00 | [Slides](final/recording/01_Eva/01_Eva_Slides.pdf) · [Script](final/recording/01_Eva/01_Eva_Script.pdf) |
| Abbas | 10–14 | Modeling and inference | 5:30 | [Slides](final/recording/02_Abbas/02_Abbas_Slides.pdf) · [Script](final/recording/02_Abbas/02_Abbas_Script.pdf) |
| Rithika | 15–18 | Scheduling and results | 4:30 | [Slides](final/recording/03_Rithika/03_Rithika_Slides.pdf) · [Script](final/recording/03_Rithika/03_Rithika_Script.pdf) |
| Ghina | 19–22 | Conclusions and pilot | 3:00 | [Slides](final/recording/04_Ghina/04_Ghina_Slides.pdf) · [Script](final/recording/04_Ghina/04_Ghina_Script.pdf) |

The [final folder](final/) contains the complete group project. The earlier five-page report in [report](report/) and the 12-slide presentation in [presentation](presentation/) cover only the modeling and scheduling work.

## Analysis files

[Data preparation and exploration](sta325-project-scratch.qmd) · [Cleaned visits](data/food_clean.csv) · [Run instructions](analysis/README.md) · [Results](results/) · [Chart data](presentation/Chicago_Chart_Data.xlsx?raw=true)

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

## Why keep logistic regression?

The decision is who gets the next open slot. Holding cost, deadline and other characteristics fixed, the model estimates a 16.6% chance of a critical finding for the restaurant with one previous critical violation and 13.5% for the one without. That comparison gives the first restaurant priority. A separate time model found a 4.6 percentage point gap at 12 months (95% interval 1.2 to 7.9). The evidence for distinct time trends was weak (joint p = 0.41). Use history as a priority signal and avoid an automatic cutoff.

We examined [13 time specifications](results/validation.csv) and checked [27 additional settings](results/benchmark_validation.csv) for ridge, lasso, a tree and a random forest. The latter checks came after the main analysis and used only the training and validation periods. They left the original model and scheduling comparison unchanged. **23.2** is the model’s validation average per 100 in January–June 2014. **22.3** is its test average in July–December after refitting.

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
5. [Model checks](analysis/05_checks.R) runs inside the first step and examines age, violation counts, influential observations and the time interaction.
6. [Additional classifiers](analysis/06_benchmarks.py) reproduces the classifier comparison on slide 12. After the R analysis, run the following in a Python environment.

```sh
python3 -m pip install -r analysis/requirements.txt
python3 analysis/06_benchmarks.py
```

The [validation table](results/validation.csv), [paired differences](results/paired_intervals.csv), [inspection-level rankings](results/rank_audit.csv) and [protected-slot comparison](results/coverage_sensitivity.csv) contain the underlying results.

## Team and sources

Abbas Naqvi, Rithika Saravanan, Eva Agarwal and Ghina Mohammad.

[City of Chicago source data](https://github.com/Chicago/food-inspections-evaluation/tree/master/DATA) · [Original scheduling evaluation](https://chicago.github.io/food-inspections-evaluation/) · [Team repository](https://github.com/eva163x/well-contamination)
