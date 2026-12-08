//*************************************************************************/
/* HIM 6464C Final Project                                               */
/* Evidence-Based Quality Improvement Analytics Project                  */
/*************************************************************************/

/* Name(s): 
Daniel McFarland
Jamal Baptista
Amadin Izevbigie*/
/* Group 4: */
/* GitHub URL: https://github.com/saxomaniac/HIM6464_Final_Project_Group4*/
/* Research Question: Among patients aged 40-74 receiving primary care 
in our health system, is rural residence associated with 
lower odds of being up to date on breast cancer screening 
compared with urban residence, after adjusting for
age, insurance type, annual wellness visit completion,
and no-show history?*/

/*************************************************************************/
/* LIBNAME STATEMENT                                                     */
/*************************************************************************/

libname final "K:\";
proc contents data=final.bc; run;

/*************************************************************************/
/* ODS HTML SETUP                                                       */
/*************************************************************************/

ods graphics on;
ods html5 (id=report) path="K:\"
          file="Final_Project.html"
          style=htmlblue
          options(bitmap_mode='inline');
ods escapechar='^';
title;
footnote;

/*************************************************************************/
/* PART 1: RESEARCH QUESTION                                         */
/*************************************************************************/

ods text = "^{style [fontweight=bold fontsize=14pt]Research Question}";
ods text = "Among patients aged 40-74 receiving primary care in our health system, 
is rural residence associated with lower odds of being up to date on breast cancer 
screening compared with urban residence, after adjusting for age, insurance type, 
annual wellness visit completion, and no-show history?";

ods text = "^{style [fontweight=bold]Hypothesis}";
ods text = "Rural residence will be associated with lower odds of being up to date on 
breast cancer screening compared with urban residence, independent of age, insurance 
type, annual wellness visit completion, and no-show history.";
/*************************************************************************/
/* PART 2: ANALYSIS - DATA MANAGEMENT                                    */
/*************************************************************************/

/* ---- Formats ---- */
proc format;
  value agegrp  1 = '40-49'
                2 = '50-64'
                3 = '65-74';
  value noshow  0 = 'None'
                1 = '1 missed appointment'
                2 = '2 missed appointments';
  value screen  1 = 'Up to date'
                0 = 'Not up to date';
run;

/* ---- Working dataset with recodes, formats, and labels ---- */
data bc_clean;
  set final.bc;

  /* Age groups for descriptive table (age stays continuous in models) */
  if 40 <= Age <= 49 then Age_Group = 1;
  else if 50 <= Age <= 64 then Age_Group = 2;
  else if 65 <= Age <= 74 then Age_Group = 3;

  /* Numeric outcome (1 = up to date) for graphs */
  if Up_To_Date_Screening = 'Yes' then Screened = 1;
  else if Up_To_Date_Screening = 'No' then Screened = 0;

  format Age_Group agegrp. No_Show_History noshow. Screened screen.;

  label Patient_ID                   = 'Patient ID'
        Age                          = 'Age (years)'
        Age_Group                    = 'Age Group'
        Race_Ethnicity               = 'Race/Ethnicity'
        Insurance                    = 'Insurance Type'
        Rural_Urban                  = 'Residence'
        Clinic_ID                    = 'Primary Care Clinic'
        Annual_Wellness_Visit        = 'Annual Wellness Visit'
        No_Show_History              = 'No-Show History (Prior Year)'
        PCP_Assigned                 = 'PCP Assigned'
        Reminder_Sent                = 'Screening Reminder Sent'
        Up_To_Date_Screening         = 'Up to Date on Screening'
        Screened                     = 'Screening Status'
        Prior_Imaging_Outside_System = 'Prior Imaging Outside System'
        Prior_Imaging_Available      = 'Outside Imaging Available'
        HIE_Connected                = 'HIE Connected'
        Imaging_Record_Complete      = 'Imaging Record Complete'
        Callback_Required            = 'Callback Required';
run;

/* ---- Recode check (shown in EG only, kept out of the HTML report) ---- */
ods html5 (id=report) exclude all;
proc freq data=bc_clean;
  tables Age_Group*Age Screened*Up_To_Date_Screening / list missing nopercent nocum;
  format Age_Group Screened;   /* show raw codes to verify recodes */
run;
ods html5 (id=report) exclude none;

/* ---- Methods text ---- */
ods text = "^{style [fontweight=bold fontsize=14pt]Methods}";
ods text = "^{style [fontweight=bold]Data Preparation}";
ods text = "The analytic dataset included 500 primary care patients aged 40-74 years, 
consistent with the current USPSTF breast cancer screening age range; therefore, 
no exclusions were required. A working copy of the dataset was created so the 
original data remained unchanged. Age was grouped into three categories 
(40-49, 50-64, 65-74) for descriptive purposes and retained as a continuous 
variable in regression models. No-show history was treated as a categorical 
variable (none, 1, or 2 missed appointments). A numeric indicator of screening 
status (1 = up to date, 0 = not up to date) was created for graphing. 
Formats and descriptive labels were applied to all analysis variables.";

ods text = "^{style [fontweight=bold]Data Quality}";
ods text = "All variables were checked for missing values and out-of-range values. 
No missing values were identified, and all values fell within the ranges 
specified in the data dictionary.";

/* ---- Data quality check (shown in report) ---- */
title1 "Data Quality Check: Continuous Variables";
proc means data=bc_clean n nmiss min max mean maxdec=1;
  var Age;
run;

title1 "Data Quality Check: Categorical Variables";
proc freq data=bc_clean;
  tables Race_Ethnicity Insurance Rural_Urban Annual_Wellness_Visit
         No_Show_History Up_To_Date_Screening / missing nocum;
run;
/*************************************************************************/
/* TABLE 1: DESCRIPTIVE ANALYSIS                                        */
/*************************************************************************/

ods text = "^{style [fontweight=bold fontsize=14pt]Results}";

title1 "Table 1. Study Population Characteristics by Residence";

/* Categorical characteristics: column % within rural and urban, chi-square tests */
ods select CrossTabFreqs ChiSq;
proc freq data=bc_clean;
  tables (Age_Group Race_Ethnicity Insurance Annual_Wellness_Visit
          No_Show_History PCP_Assigned Reminder_Sent
          HIE_Connected Imaging_Record_Complete) * Rural_Urban
         / chisq norow nopercent;
run;

/* Age as a continuous variable: means by residence, t-test */
title1 "Table 1 (continued). Mean Age by Residence";
ods select Statistics TTests;
proc ttest data=bc_clean;
  class Rural_Urban;
  var Age;
run;

ods text = "^{style [fontweight=bold]Interpretation of Table 1}";
ods text = "Of the 500 patients, 170 (34.0^{unicode 0025}) lived in rural areas and 330 (66.0^{unicode 0025}) 
lived in urban areas. Rural and urban patients were similar in age (mean 57.1 vs. 
58.2 years, p = 0.26), race/ethnicity, insurance type, annual wellness visit 
completion, no-show history, PCP assignment, and receipt of screening reminders 
(all p > 0.05). However, rural patients were substantially less likely to be 
connected to the health information exchange (56.5^{unicode 0025} vs. 82.4^{unicode 0025}, p < 0.001) and 
more likely to have an incomplete breast imaging record (17.1^{unicode 0025} vs. 7.9^{unicode 0025}, 
p = 0.002). These differences suggest that screening documentation may be less 
complete for rural patients, which is addressed in the EHR Data Validity 
Assessment.";

/*************************************************************************/
/* TABLE 2: SCREENING STATUS BY RESIDENCE (RESEARCH QUESTION)            */
/*************************************************************************/

title1 "Table 2. Breast Cancer Screening Status by Residence";
ods select CrossTabFreqs ChiSq;
proc freq data=bc_clean;
  tables Rural_Urban * Up_To_Date_Screening / chisq nocol nopercent;
run;

ods text = "^{style [fontweight=bold]Interpretation of Table 2}";
ods text = "Overall, 76.4^{unicode 0025} of patients were up to date on breast cancer screening. 
Rural patients were less likely to be up to date than urban patients (70.6^{unicode 0025} vs. 
79.4^{unicode 0025}), an absolute difference of 8.8 percentage points. This difference was 
statistically significant (chi-square = 4.83, p = 0.028).";
title;

/*************************************************************************/
/* GRAPH 1                                                              */
/*************************************************************************/

title1 "Figure 1. Percentage of Patients Up to Date on Breast Cancer Screening by Residence";
proc sgplot data=bc_clean;
  vbar Rural_Urban / response=Screened stat=mean datalabel
                     fillattrs=(color=cx4A7EBB) barwidth=0.5;
  refline 0.764 / axis=y lineattrs=(pattern=dash color=gray)
                  label="Overall (76.4%)" labelloc=inside;
  xaxis label="Residence";
  yaxis label="Percent Up to Date" values=(0 to 1 by 0.2) grid;
  format Screened percent8.1;
run;

ods text = "^{style [fontweight=bold]Interpretation of Figure 1}";
ods text = "Figure 1 shows that 70.6^{unicode 0025} of rural patients were up to date on breast 
cancer screening compared with 79.4^{unicode 0025} of urban patients. Rural patients fell below 
the overall screening rate of 76.4^{unicode 0025} (dashed line), while urban patients were above it.";

/*************************************************************************/
/* GRAPH 2                                                              */
/*************************************************************************/

title1 "Figure 2. Percentage Up to Date on Screening by Insurance Type and Residence";
footnote1 j=left h=8pt "Note: Only 6 rural and 17 urban patients were uninsured; percentages for this group are unstable.";
proc sgplot data=bc_clean;
  vbar Insurance / response=Screened stat=mean group=Rural_Urban
                   groupdisplay=cluster datalabel;
  xaxis label="Insurance Type";
  yaxis label="Percent Up to Date" values=(0 to 1 by 0.2) grid;
  keylegend / title="Residence";
  format Screened percent8.1;
run;
footnote;

ods text = "^{style [fontweight=bold]Interpretation of Figure 2}";
ods text = "The rural-urban gap in screening differed by insurance type. The largest 
gap was among commercially insured patients (70.6^{unicode 0025} rural vs. 84.5^{unicode 0025} urban) and 
Medicaid patients (63.3^{unicode 0025} vs. 73.8^{unicode 0025}). Screening rates were nearly identical among 
Medicare patients (75.5^{unicode 0025} vs. 76.9^{unicode 0025}). Because commercially insured rural patients 
represent the largest rural subgroup (n = 85), outreach targeted to this group 
may have the greatest impact on the overall rural screening rate.";
title;
/*************************************************************************/
/* CRUDE LOGISTIC REGRESSION                                            */
/*************************************************************************/

title1 "Table 3. Crude Logistic Regression: Odds of Being Up to Date on Screening";
ods select ResponseProfile ParameterEstimates OddsRatios;
proc logistic data=bc_clean;
  class Rural_Urban(ref='Urban') / param=ref;
  model Up_To_Date_Screening(event='Yes') = Rural_Urban;
run;

ods text = "^{style [fontweight=bold]Interpretation of Crude Model}";
ods text = "Without adjustment, rural patients had 38^{unicode 0025} lower odds of being up to date 
on breast cancer screening than urban patients (OR = 0.62, 95^{unicode 0025} CI 0.41-0.95, 
p = 0.029). Because the confidence interval does not include 1, this association 
is statistically significant.";

/*************************************************************************/
/* ADJUSTED LOGISTIC REGRESSION                                         */
/*************************************************************************/

title1 "Table 4. Adjusted Logistic Regression: Odds of Being Up to Date on Screening";
ods select ResponseProfile ParameterEstimates OddsRatios Association;
proc logistic data=bc_clean;
  class Rural_Urban(ref='Urban')
        Insurance(ref='Commercial')
        Annual_Wellness_Visit(ref='No')
        No_Show_History(ref='None') / param=ref;
  model Up_To_Date_Screening(event='Yes') = Rural_Urban Age Insurance
        Annual_Wellness_Visit No_Show_History;
run;
title;

ods text = "^{style [fontweight=bold]Interpretation of Adjusted Model}";
ods text = "After adjusting for age, insurance type, annual wellness visit completion, 
and no-show history, rural residence remained significantly associated with lower 
odds of being up to date on screening (adjusted OR = 0.59, 95^{unicode 0025} CI 0.39-0.92, 
p = 0.019). Patients who completed an annual wellness visit had higher odds of 
being up to date (OR = 1.56, 95^{unicode 0025} CI 1.00-2.43), and patients with two missed 
appointments in the prior year had lower odds (OR = 0.52, 95^{unicode 0025} CI 0.30-0.90). 
Medicaid coverage showed a borderline association with lower odds (OR = 0.58, 
95^{unicode 0025} CI 0.33-1.01). Age was not associated with screening status.";

ods text = "^{style [fontweight=bold]Crude vs. Adjusted Comparison}";
ods text = "The odds ratio for rural residence changed by less than 5^{unicode 0025} after 
adjustment (crude OR = 0.62; adjusted OR = 0.59), well below the 10^{unicode 0025} threshold 
commonly used to identify confounding. This indicates that the rural-urban 
screening gap is not explained by differences in age, insurance, wellness visit 
completion, or appointment adherence, which is consistent with Table 1 showing 
that rural and urban patients were similar on these characteristics. These 
results support the hypothesis.";


/*************************************************************************/
/* PART 3: EHR DATA VALIDITY                                             */
/*************************************************************************/

ods text = "^{style [fontweight=bold fontsize=14pt]EHR Data Validity Assessment}";
ods text = "[Placeholder - Part 3 text to be added]";

/*************************************************************************/
/* PART 4: EXECUTIVE RECOMMENDATION                                      */
/*************************************************************************/

ods text = "^{style [fontweight=bold fontsize=14pt]Executive Recommendation}";
ods text = "[Placeholder - Part 4 text to be added]";

/*************************************************************************/
/* PART 5: AI EVALUATION                                                 */
/*************************************************************************/

ods text = "^{style [fontweight=bold fontsize=14pt]AI Evaluation}";
ods text = "[Placeholder - Part 5 text to be added]";

/*************************************************************************/
/* CLOSE ODS                                                             */
/*************************************************************************/

ods html5 (id=report) close;

%LET _CLIENTTASKLABEL=;
%LET _CLIENTPROCESSFLOWNAME=;
%LET _CLIENTPROJECTPATH=;
%LET _CLIENTPROJECTPATHHOST=;
%LET _CLIENTPROJECTNAME=;
%LET _SASPROGRAMFILE=;
%LET _SASPROGRAMFILEHOST=;

;*';*";*/;quit;run;
ODS _ALL_ CLOSE;
