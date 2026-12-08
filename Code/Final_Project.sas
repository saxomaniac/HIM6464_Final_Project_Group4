/* ----------------------------------------
Code exported from SAS Enterprise Guide
DATE: Tuesday, December 8, 2026     TIME: 9:07:03 PM
PROJECT: Project
PROJECT PATH: K:\Project.egp
---------------------------------------- */

/* ---------------------------------- */
/* MACRO: enterpriseguide             */
/* PURPOSE: define a macro variable   */
/*   that contains the file system    */
/*   path of the WORK library on the  */
/*   server.  Note that different     */
/*   logic is needed depending on the */
/*   server type.                     */
/* ---------------------------------- */
%macro enterpriseguide;
%global sasworklocation;
%local tempdsn unique_dsn path;

%if &sysscp=OS %then %do; /* MVS Server */
	%if %sysfunc(getoption(filesystem))=MVS %then %do;
        /* By default, physical file name will be considered a classic MVS data set. */
	    /* Construct dsn that will be unique for each concurrent session under a particular account: */
		filename egtemp '&egtemp' disp=(new,delete); /* create a temporary data set */
 		%let tempdsn=%sysfunc(pathname(egtemp)); /* get dsn */
		filename egtemp clear; /* get rid of data set - we only wanted its name */
		%let unique_dsn=".EGTEMP.%substr(&tempdsn, 1, 16).PDSE"; 
		filename egtmpdir &unique_dsn
			disp=(new,delete,delete) space=(cyl,(5,5,50))
			dsorg=po dsntype=library recfm=vb
			lrecl=8000 blksize=8004 ;
		options fileext=ignore ;
	%end; 
 	%else %do; 
        /* 
		By default, physical file name will be considered an HFS 
		(hierarchical file system) file. 
		*/
		%if "%sysfunc(getoption(filetempdir))"="" %then %do;
			filename egtmpdir '/tmp';
		%end;
		%else %do;
			filename egtmpdir "%sysfunc(getoption(filetempdir))";
		%end;
	%end; 
	%let path=%sysfunc(pathname(egtmpdir));
    %let sasworklocation=%sysfunc(quote(&path));  
%end; /* MVS Server */
%else %do;
	%let sasworklocation = "%sysfunc(getoption(work))/";
%end;
%if &sysscp=VMS_AXP %then %do; /* Alpha VMS server */
	%let sasworklocation = "%sysfunc(getoption(work))";                         
%end;
%if &sysscp=CMS %then %do; 
	%let path = %sysfunc(getoption(work));                         
	%let sasworklocation = "%substr(&path, %index(&path,%str( )))";
%end;
%mend enterpriseguide;

%enterpriseguide


/* Conditionally delete set of tables or views, if they exists          */
/* If the member does not exist, then no action is performed   */
%macro _eg_conditional_dropds /parmbuff;
	
   	%local num;
   	%local stepneeded;
   	%local stepstarted;
   	%local dsname;
	%local name;

   	%let num=1;
	/* flags to determine whether a PROC SQL step is needed */
	/* or even started yet                                  */
	%let stepneeded=0;
	%let stepstarted=0;
   	%let dsname= %qscan(&syspbuff,&num,',()');
	%do %while(&dsname ne);	
		%let name = %sysfunc(left(&dsname));
		%if %qsysfunc(exist(&name)) %then %do;
			%let stepneeded=1;
			%if (&stepstarted eq 0) %then %do;
				proc sql;
				%let stepstarted=1;

			%end;
				drop table &name;
		%end;

		%if %sysfunc(exist(&name,view)) %then %do;
			%let stepneeded=1;
			%if (&stepstarted eq 0) %then %do;
				proc sql;
				%let stepstarted=1;
			%end;
				drop view &name;
		%end;
		%let num=%eval(&num+1);
      	%let dsname=%qscan(&syspbuff,&num,',()');
	%end;
	%if &stepstarted %then %do;
		quit;
	%end;
%mend _eg_conditional_dropds;


/* save the current settings of XPIXELS and YPIXELS */
/* so that they can be restored later               */
%macro _sas_pushchartsize(new_xsize, new_ysize);
	%global _savedxpixels _savedypixels;
	options nonotes;
	proc sql noprint;
	select setting into :_savedxpixels
	from sashelp.vgopt
	where optname eq "XPIXELS";
	select setting into :_savedypixels
	from sashelp.vgopt
	where optname eq "YPIXELS";
	quit;
	options notes;
	GOPTIONS XPIXELS=&new_xsize YPIXELS=&new_ysize;
%mend _sas_pushchartsize;

/* restore the previous values for XPIXELS and YPIXELS */
%macro _sas_popchartsize;
	%if %symexist(_savedxpixels) %then %do;
		GOPTIONS XPIXELS=&_savedxpixels YPIXELS=&_savedypixels;
		%symdel _savedxpixels / nowarn;
		%symdel _savedypixels / nowarn;
	%end;
%mend _sas_popchartsize;


%*--------------------------------------------------------------*
 * Tests the current version against a required version. A      *
 * negative result means that the SAS server version is less    *
 * than the version required.  A positive result means that     *
 * the SAS server version is greater than the version required. *
 * A result of zero indicates that the SAS server is exactly    *
 * the version required.                                        *
 *                                                              *
 * NOTE: The parameter maint is optional.                       *
 *--------------------------------------------------------------*;
%macro _SAS_VERCOMP(major, minor, maint);
    %_SAS_VERCOMP_FV(&major, &minor, &maint, &major, &minor, &maint)
%mend _SAS_VERCOMP;

%*--------------------------------------------------------------*
 * Tests the current version against either the required        *
 * foundation or Viya required version depending on whether the *
 * SYSVLONG version is a foundation or Viya one. A negative     *
 * result means that the SAS server version is less than the    *
 * version required.  A positive result means that the SAS      *
 * server version is greater than the version required. A       *
 * result of zero indicates that the SAS server is exactly the  *
 * version required.                                            *
 *                                                              *
 * NOTE: The *maint parameters are optional.                    *
 *--------------------------------------------------------------*;
%macro _SAS_VERCOMP_FV(fmajor, fminor, fmaint, vmajor, vminor, vmaint);
    %local major;
    %local minor;
    %local maint;
    %local CurMaj;
    %local CurMin;
    %local CurMnt;

    %* Pull the current version string apart.;
    %let CurMaj = %scan(&sysvlong, 1, %str(.));

    %* The Viya version number has a V on the front which means
       we need to adjust the Maint SCAN funtion index and also
       get the appropriate parameters for the major, minor, and
       maint values we need to check against (foundation or Viya);
    %if %eval(&CurMaj EQ V) %then
        %do;
		   %*   MM mm t           MM = Major version , mm = Minor version , t = Maint version ;
		   %* V.03.04M2P07112018 ;

            %let major = &vmajor;
            %let minor = &vminor;
            %let maint = &vmaint;
			%let CurMaj = %scan(&sysvlong, 2, %str(.));
			%* Index is purposely 2 because V is now one of the scan delimiters ;
			%let CurMin = %scan(&sysvlong, 2, %str(.ABCDEFGHIKLMNOPQRSTUVWXYZ));
			%let CurMnt = %scan(&sysvlong, 3, %str(.ABCDEFGHIKLMNOPQRSTUVWXYZ));
        %end;
    %else
        %do;
		    %* M mm    t           M = Major version , mm = Minor version , t = Maint version ;  
		    %* 9.01.02M0P11212005 ;

            %let major = &fmajor;
            %let minor = &fminor;
            %let maint = &fmaint;
			%let CurMin = %scan(&sysvlong, 2, %str(.));
			%let CurMnt = %scan(&sysvlong, 4, %str(.ABCDEFGHIKLMNOPQRSTUVWXYZ));
        %end;

    %* Now perform the version comparison.;
    %if %eval(&major NE &CurMaj) %then
        %eval(&CurMaj - &major);
    %else
        %if %eval(&minor NE &CurMin) %then
            %eval(&CurMin - &minor);
        %else
            %if "&maint" = "" %then
                %str(0);
            %else
                %eval(&CurMnt - &maint);
%mend _SAS_VERCOMP_FV;

%*--------------------------------------------------------------*
 * This macro calls _SAS_VERCONDCODE_FV() with the passed       *
 * version. If the current server version matches or is newer,  *
 * then the true code (tcode) is executed, else the false code  *
 * (fcode) is executed.                                         *
 * Example:                                                     *
 *  %let isV92 =                                                *
 *     %_SAS_VERCONDCODE(9,2,0,                                 *
 *         tcode=%nrstr(Yes),                                   *
 *         fcode=%nrstr(No))                                    *
 *--------------------------------------------------------------*;
%macro _SAS_VERCONDCODE( major, minor, maint, tcode=, fcode= );
    %_SAS_VERCONDCODE_FV( &major, &minor, &maint, &major, &minor, &maint, &tcode, fcode )
%mend _SAS_VERCONDCODE;

%*--------------------------------------------------------------*
 * This macro calls _SAS_VERCOMP_FV() with the passed versions. *
 * If the current server version matches or is newer, then the  *
 * true code (tcode) is executed, else the false code (fcode)   *
 * is executed.                                                 *
 * Example:                                                     *
 *  %let isV92 =                                                *
 *     %_SAS_VERCONDCODE_FV(9,2,0, 3,5,0                        *
 *         tcode=%nrstr(Yes),                                   *
 *         fcode=%nrstr(No))                                    *
 *--------------------------------------------------------------*;
%macro _SAS_VERCONDCODE_FV( fmajor, fminor, fmaint, vmajor, vminor, vmaint, tcode=, fcode= );
    %if %_SAS_VERCOMP_FV(&fmajor, &fminor, &fmaint, &vmajor, &vminor, &vmaint) >= 0 %then
        %do;
        &tcode
        %end;
    %else
        %do;
        &fcode
        %end;
%mend _SAS_VERCONDCODE_FV;

%*--------------------------------------------------------------*
 * Tests the current version to see if it is a Viya version     *
 * number.                                                      *
 * A result of 1 indicates that the SAS server is a Viya        *
 * server.                                                      *
 * A zero result indicates that the server version is not       *
 * that of a Viya server.                                       *
 *--------------------------------------------------------------*;
%macro _SAS_ISVIYA;
    %local Major;

    %* Get the major component of the current version string.;
    %let Major = %scan(&sysvlong, 1, %str(.));

    %* Check if it it V for Viya.;
    %if %eval(&Major EQ V) %then
        %str(1);
    %else
        %str(0);
%mend _SAS_ISVIYA;


ODS PROCTITLE;
OPTIONS DEV=SVG;
GOPTIONS XPIXELS=0 YPIXELS=0;
%macro HTML5AccessibleGraphSupported;
    %if %_SAS_VERCOMP_FV(9,4,4, 0,0,0) >= 0 %then ACCESSIBLE_GRAPH;
%mend;
FILENAME EGHTMLX TEMP;
ODS HTML5(ID=EGHTMLX) FILE=EGHTMLX
    OPTIONS(BITMAP_MODE='INLINE')
    %HTML5AccessibleGraphSupported
    ENCODING='utf-8'
    STYLE=HtmlBlue
    NOGTITLE
    NOGFOOTNOTE
    GPATH=&sasworklocation
;

/*   START OF NODE: Program   */
%LET _CLIENTTASKLABEL='Program';
%LET _CLIENTPROCESSFLOWNAME='Process Flow';
%LET _CLIENTPROJECTPATH='K:\Project.egp';
%LET _CLIENTPROJECTPATHHOST='NET2777113';
%LET _CLIENTPROJECTNAME='Project.egp';
%LET _SASPROGRAMFILE='';
%LET _SASPROGRAMFILEHOST='';

/*************************************************************************/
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
