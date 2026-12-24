* =====================================================================================
* Regressions, tables and figures for "Walking the Tech Talk?" (JFQA)
*
* Runs on the regression data built by the Python steps of this package
* (output/regression_data.csv: one row per earnings call, 129,066 calls),
* prepares every regression variable, and writes all tables to output/tables/.
*
* Authors' run: Stata 19.5. Requires (ssc install ...): reghdfe ftools estout outreg2 winsor egenmore
* Usage: run from the replication_package folder:   do stata/regressions.do
*        on the pseudo data (code/make_pseudo_data.py):  do stata/regressions.do pseudo
*        (pseudo data are random; results from them are meaningless)
* =====================================================================================

clear all
set more off
args mode
global ROOT "`c(pwd)'"
if "`mode'" == "pseudo" {
    global DATA "$ROOT/pseudo_data/regression_data_pseudo.csv"   // from code/make_pseudo_data.py
    global OUT  "$ROOT/output/tables_pseudo"
}
else {
    global DATA "$ROOT/output/regression_data.csv"   // from code/16_build_regression_data.py
    global OUT  "$ROOT/output/tables"
}
capture mkdir "$ROOT/output"
capture mkdir "$OUT"

capture log close
log using "$OUT/regression_log", replace
cd "$OUT"

*** Load data
import delimited "$DATA", clear



***************************************************************************************
**** Part 0: Data preparation
***************************************************************************************
* check number of observations
count
if "`mode'" != "pseudo" assert r(N) == 129066

* Earnings surprise in percentage
replace ue = ue*100

* CAR in percentage
gen car_1_1_p = car_1_1*100

* Winsorize dependent variable -- CAR
foreach wvar of varlist car_1_1_p{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

* Winsorize control variables
foreach wvar of varlist ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

*** Generate Year-Quarter for eventdate_n
capture drop year
capture drop ym
capture drop quarter_event
gen year = floor(eventdate_est / 10000)
gen ym = floor(eventdate_est / 100)
gen quarter_event = floor(ym/100) * 100 + floor((ym - floor(ym/100) * 100 - 1)/3) + 1



**** Generate Emtech-Inv Measures
foreach wvar of varlist freq_90_t3_inv_electra freq_80_t3_inv_electra freq_85_t3_inv_electra freq_95_t3_inv_electra freq_80_t3_inv_mpnet freq_85_t3_inv_mpnet freq_95_t3_inv_mpnet freq_90_t1_inv_electra freq_90_t2_inv_electra{
				* Fill nan with 0
				replace `wvar' = 0 if missing(`wvar')
				
				* generete dummy for positive values
				gen d_`wvar' = 0
				replace d_`wvar' = 1 if `wvar' > 0 & `wvar'!=.
				
				* generate scaled variable 
				gen et_`wvar' = `wvar'/n_words_split*100
				
}

* winsorize frequency for summary stats, and EmTech level for regression
foreach wvar of varlist freq_90_t3_inv_electra freq_80_t3_inv_electra freq_85_t3_inv_electra freq_95_t3_inv_electra freq_80_t3_inv_mpnet freq_85_t3_inv_mpnet freq_95_t3_inv_mpnet freq_90_t1_inv_electra freq_90_t2_inv_electra et_freq_90_t3_inv_electra{
				
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}


* standardize fraction level within sample mentioning EmTech-Investment
foreach wvar of varlist et_freq_90_t3_inv_electra{
				egen `wvar'_std = std(`wvar') if d_freq_90_t3_inv_electra == 1
}


**** Generate Emtech-Inv Measures -- Successful v.s. Unsuccessful EmTech
foreach wvar of varlist success_50 success_66 success_75 success_80 fail_50 fail_66 fail_75 fail_80{
				* Fill nan with 0
				replace `wvar' = 0 if missing(`wvar')
				
				* generete dummy for positive values
				gen d_`wvar' = 0
				replace d_`wvar' = 1 if `wvar' > 0 & `wvar'!=.
								
}

********************************************
*** Patents and Job Postings data
********************************************
****************
** Patents
****************
*** Exploitative patents or not -- EmTech-specific
* fill nan with 0
foreach wvar of varlist pt_n_ap_val_emtech_inv_4q pt_n_val_emtech_inv_12q pt_n_ap_val_em_4q_exp pt_n_ap_val_em_4q_no_exp pt_n_val_em_12q_exp pt_n_val_em_12q_no_exp{
				* Fill nan with 0
				replace `wvar' = 0 if missing(`wvar')
}



* winsorize 
foreach wvar of varlist pt_n_ap_val_emtech_inv_4q pt_n_val_emtech_inv_12q pt_n_ap_val_em_4q_exp pt_n_ap_val_em_4q_no_exp pt_n_val_em_12q_exp pt_n_val_em_12q_no_exp{			
				* winsorize
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}



****************
** Job postings
****************
* generate dummy of emtech-inv related job postings
gen d_jp_num_emtech_inv_4q = 0
replace d_jp_num_emtech_inv_4q = 1 if jp_num_emtech_inv_4q>0 & jp_num_emtech_inv_4q!=.

****************
** Patents number and citations
****************
*** Exploitative patents or not -- EmTech-specific
* fill nan with 0
foreach wvar of varlist pt_n_ap_num_emtech_inv_4q pt_n_num_emtech_inv_12q pt_n_ap_num_em_4q_exp pt_n_ap_num_em_4q_no_exp pt_n_num_em_12q_exp pt_n_num_em_12q_no_exp{
				* Fill nan with 0
				replace `wvar' = 0 if missing(`wvar')
}


* winsorize 
foreach wvar of varlist pt_n_ap_num_emtech_inv_4q pt_n_num_emtech_inv_12q pt_n_ap_num_em_4q_exp pt_n_ap_num_em_4q_no_exp pt_n_num_em_12q_exp pt_n_num_em_12q_no_exp{			
				* winsorize
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

****************
** Patents citation
****************
*** Exploitative patents or not -- EmTech-specific
* fill nan with 0
foreach wvar of varlist pt_n_ap_cit_em_4q pt_n_ap_cit_em_4q_exp pt_n_ap_cit_em_4q_no_exp pt_n_cit_em_12q pt_n_cit_em_12q_exp pt_n_cit_em_12q_no_exp{
				* Fill nan with 0
				replace `wvar' = 0 if missing(`wvar')
}


* winsorize 
foreach wvar of varlist pt_n_ap_cit_em_4q pt_n_ap_cit_em_4q_exp pt_n_ap_cit_em_4q_no_exp pt_n_cit_em_12q pt_n_cit_em_12q_exp pt_n_cit_em_12q_no_exp{			
				* winsorize
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}



****************
*** Sentiment
****************
*** fill nan with 0, and make percentage
foreach wvar of varlist st_m1_ex st_m1_neg st_m1_pos st_m2_ex st_m2_neg st_m2_pos{
				replace `wvar' = 0 if missing(`wvar')
				replace `wvar' = `wvar'*100
				
}

*** generate net sentiment for EmTech discussion
gen st_m1_sentiment = st_m1_pos - st_m1_neg
gen st_m2_sentiment = st_m2_pos - st_m2_neg


*** winsorize sentiment
foreach wvar of varlist st_m1_ex st_m1_neg st_m1_pos st_m1_sentiment st_m2_ex st_m2_neg st_m2_pos st_m2_sentiment{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

*** standardize
foreach wvar of varlist st_m1_neg st_m1_pos st_m1_sentiment st_m2_neg st_m2_pos st_m2_sentiment{
                egen `wvar'_std = std(`wvar')
}

****************
*** CAV
****************
*** winsorize 
foreach wvar of varlist cnav_dol_adj{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}


*** Check whether CAR and all controls are winsorized
sum car_1_1_p ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex,d

*** Alternative and pre-event CAR windows (Figures IA.1 and IA.2)
*** Pre-event windows
label variable car_4_2 "CAR[-4_-2]"
label variable car_5_2 "CAR[-5_-2]"
label variable car_6_2 "CAR[-6_-2]"
label variable car_8_2 "CAR[-8_-2]"
label variable car_10_2 "CAR[-10_-2]"
label variable car_12_2 "CAR[-12_-2]"
label variable car_14_2 "CAR[-14_-2]"




*** Alternative windows
label variable car_2_2 "CAR[-2_+2]"
label variable car_3_3 "CAR[-3_+3]"
label variable car_5_5 "CAR[-5_+5]"
label variable car_1_2 "CAR[-1_+2]"
label variable car_0_1 "CAR[0_+1]"
label variable car_0_2 "CAR[0_+2]"
label variable car_0_3 "CAR[0_+3]"
label variable car_0_5 "CAR[0_+5]"

*** calculate percentage
foreach wvar of varlist car_0_1 car_0_2 car_0_3 car_0_5 car_2_2 car_3_3 car_5_5 car_1_2 car_4_2 car_5_2 car_6_2 car_8_2 car_10_2 car_12_2 car_14_2{
                replace `wvar' = `wvar'*100
}

*** winsorize 
foreach wvar of varlist car_0_1 car_0_2 car_0_3 car_0_5 car_2_2 car_3_3 car_5_5 car_1_2 car_4_2 car_5_2 car_6_2 car_8_2 car_10_2 car_12_2 car_14_2{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

*** Sentiment controls for alternative dictionaries (Table IA.5)
* make percentage
foreach wvar of varlist st_m1_80_t3_electra st_m1_85_t3_electra st_m1_95_t3_electra st_m1_80_t3_mpnet st_m1_85_t3_mpnet st_m1_95_t3_mpnet st_m1_90_t1_electra st_m1_90_t2_electra{
				replace `wvar' = `wvar'*100		
}

*** winsorize sentiment
foreach wvar of varlist st_m1_80_t3_electra st_m1_85_t3_electra st_m1_95_t3_electra st_m1_80_t3_mpnet st_m1_85_t3_mpnet st_m1_95_t3_mpnet st_m1_90_t1_electra st_m1_90_t2_electra{
                winsor `wvar', gen(`wvar'_w) p(0.01)
                replace `wvar' = `wvar'_w
                drop `wvar'_w
}

/* Label Setting */
* Dependent variable
label variable car_1_1_p "CAR[-1_+1] (%)"
label variable cnav_dol_adj "CAV"
label variable pt_n_ap_val_emtech_inv_4q "MV-PTApp(1Y)"
label variable pt_n_ap_val_em_4q_exp "MV-PTApp(1Y) -- Exploitative"
label variable pt_n_ap_val_em_4q_no_exp "MV-PTApp(1Y) -- Exploratory"
label variable pt_n_val_emtech_inv_12q "MV-PT(3Y)"
label variable pt_n_val_em_12q_exp "MV-PT(3Y) -- Exploitative"
label variable pt_n_val_em_12q_no_exp "MV-PT(3Y) -- Exploratory"
label variable d_jp_num_emtech_inv_4q "Dummy--JobPost(1Y)"



* Key independent variables
label variable d_freq_90_t3_inv_electra "EmTech"
label variable freq_90_t3_inv_electra "EmTechFreq"
label variable et_freq_90_t3_inv_electra "EmTechLevel (%)"
label variable et_freq_90_t3_inv_electra_std "EmTechLevel (Std)"



* Control variables
label variable ue "Earnings surprise (%)"
label variable mtb "MTB"
label variable size "Size"
label variable mavg_return "PreEvent Return"
label variable per_uncertainty "Uncertainty (%)"
label variable st_m1_ex "Sentiment (%)"
label variable st_m2_ex "Sentiment (%, alt. model)"
label variable rd_at "RD/AT"
label variable leverage "Leverage"
label variable accruals "Accruals"
label variable earnvol "Earnings volatility"
label variable rd_textual "RDLevel (%)"
label variable tech_textual "TechLevel (%)"


***************************************************************************************
**** Table 1: Descriptive statistics
***************************************************************************************
/*  --------------- Summary Statistics --------------------------------*/
*** Summary Statistics Table -- CAR table
local vars d_freq_90_t3_inv_electra freq_90_t3_inv_electra d_success_50 d_fail_50 d_success_80 d_fail_80 size earnvol mtb leverage rd_at ue mavg_return accruals rd_textual tech_textual per_uncertainty st_m1_ex car_1_1_p cnav_dol_adj
eststo clear
*preserve

estpost tabstat `vars' , ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics) 
esttab using "Summary_statistics_20260413.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace /*append*/ substitute(\_ _) nonumber noobs

*** Summary Statistics Table -- EmTech level
local vars et_freq_90_t3_inv_electra
eststo clear
*preserve

estpost tabstat `vars'  if d_freq_90_t3_inv_electra==1, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_emtechlevel_20260413.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs		 

		 
*** Summary Statistics Table -- Patent application
local vars pt_n_ap_val_emtech_inv_4q pt_n_ap_val_em_4q_exp pt_n_ap_val_em_4q_no_exp
eststo clear
*preserve

estpost tabstat `vars'  if d_freq_90_t3_inv_electra==1 & patent_record==1, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_pt_ap_20260413.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs

		 
		 
		 
		 
*** Summary Statistics Table -- Patent granted
local vars pt_n_val_emtech_inv_12q pt_n_val_em_12q_exp pt_n_val_em_12q_no_exp
eststo clear
*preserve

estpost tabstat `vars'  if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_pt_grant_20260413.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs
		 
		 
		 

		 
*** Summary Statistics Table -- Job Postings
local vars d_jp_num_emtech_inv_4q
eststo clear
*preserve

estpost tabstat `vars'  if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_pt_grantjp_20260413.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs

*** Summary Statistics -- patent numbers and citations (Tables IA.7-IA.9)
*** Summary Statistics Table -- Patent application
local vars pt_n_ap_num_emtech_inv_4q pt_n_ap_num_em_4q_exp pt_n_ap_num_em_4q_no_exp pt_n_ap_cit_em_4q pt_n_ap_cit_em_4q_exp pt_n_ap_cit_em_4q_no_exp
eststo clear
*preserve

estpost tabstat `vars'  if d_freq_90_t3_inv_electra==1 & patent_record==1, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_pt_ap_num_cit_20260723.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs

		 
		 
		 
		 
*** Summary Statistics Table -- Patent granted
local vars pt_n_num_emtech_inv_12q pt_n_num_em_12q_exp pt_n_num_em_12q_no_exp pt_n_cit_em_12q pt_n_cit_em_12q_exp pt_n_cit_em_12q_no_exp
eststo clear
*preserve

estpost tabstat `vars'  if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, ///
		statistics(n mean  /*p10 p25*/ p50 /*p75 p90*/  sd ) columns(statistics)
esttab using "Summary_statistics_pt_grant_num_cit_20260723.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ order (`vars' ) /*
		 title("Summary Statistics" obslast*/ label replace substitute(\_ _) nonumber noobs
		 


***************************************************************************************
**** Table 2: Univariate comparisons
***************************************************************************************
* Table 2: means by group, difference (ET investment = 1 minus = 0) and
* t-statistic double-clustered by firm and year-quarter, from the regressions below
tempname t2
file open `t2' using "group_diff_clustered.tex", write replace
file write `t2' "\begin{tabular}{lcccc} \hline" _n
file write `t2' " & ET investment = 1 & ET investment = 0 & Difference & T-stat \\ \hline" _n
foreach wvar of varlist ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex{
                reghdfe `wvar' d_freq_90_t3_inv_electra, noabsorb vce(cluster permno quarter_event)

                local b = _b[d_freq_90_t3_inv_electra]
                local t = _b[d_freq_90_t3_inv_electra] / _se[d_freq_90_t3_inv_electra]
                local p = 2 * normal(-abs(`t'))
                local star = cond(`p' < 0.01, "***", cond(`p' < 0.05, "**", cond(`p' < 0.1, "*", "")))
                quietly sum `wvar' if d_freq_90_t3_inv_electra == 1 & e(sample)
                local m1 = r(mean)
                quietly sum `wvar' if d_freq_90_t3_inv_electra == 0 & e(sample)
                local m0 = r(mean)
                local lab : variable label `wvar'
                local lab = subinstr("`lab'", "%", "\%", .)
                file write `t2' "`lab' & " %9.3f (`m1') " & " %9.3f (`m0') " & " %9.3f (`b') "`star' & " %9.2f (`t') " \\" _n
}
quietly count if d_freq_90_t3_inv_electra == 1
local n1 = r(N)
quietly count if d_freq_90_t3_inv_electra == 0
local n0 = r(N)
file write `t2' "\# Observations & " %12.0fc (`n1') " & " %12.0fc (`n0') " & & \\ \hline" _n
file write `t2' "\multicolumn{5}{l}{T-statistics double-clustered by firm and year-quarter. *** p $<$ 0.01, ** p $<$ 0.05, * p $<$ 0.1} \\" _n
file write `t2' "\end{tabular}" _n
file close `t2'


***************************************************************************************
**** Table 4: Immediate stock price reaction
***************************************************************************************
*** Regression CAR with dummy -- 90 & t3
reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, noabsorb vce(cluster permno quarter_event)
outreg2 using CAR_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label adjr2 nocons 

reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, absorb(permno) vce(cluster permno quarter_event)
outreg2 using CAR_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$) adjr2 nocons 


reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 


reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table 5: Addressing selection concerns
***************************************************************************************
*** Robustness -- Continous measure for sample of EmTech-mentioning firms
label variable pastemtechinv "PastETDiscussor"

reghdfe car_1_1_p pastemtechinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p d_freq_90_t3_inv_electra pastemtechinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table 6: Investments in successful vs. unsuccessful technologies
***************************************************************************************
reghdfe car_1_1_p d_success_50 d_fail_50 ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_success_50 = d_fail_50
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p') adjr2 nocons tex

reghdfe car_1_1_p d_success_66 d_fail_66 ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_success_66 = d_fail_66
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p') adjr2 nocons tex


reghdfe car_1_1_p d_success_75 d_fail_75 ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_success_75 = d_fail_75
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p') adjr2 nocons tex

reghdfe car_1_1_p d_success_80 d_fail_80 ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_success_80 = d_fail_80
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p') adjr2 nocons tex


***************************************************************************************
**** Table 7 and Table IA.6: Successful vs. unsuccessful firms
***************************************************************************************
************** patent value -- 3Y   (Table 7)
* define variable used to classify
gen tar_var = pt_n_val_emtech_inv_12q

* get percentile of each year
bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(50)

* generate dummy for succssful and failed firms
gen d_emtech_s = 0
replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

gen d_emtech_f = 0
replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.


* run reg
reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_emtech_s = d_emtech_f
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail_pt_val_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", 50) adjr2 nocons tex

* Table 1 rows: ET investment successful/unsuccessful firm (above/below median)
estpost tabstat d_emtech_s d_emtech_f, statistics(n mean p50 sd) columns(statistics)
esttab using "Summary_statistics_firm_success.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") /*
		*/ coeflabels(d_emtech_s "ET investment successful firm (0/1, above median)" d_emtech_f "ET investment unsuccessful firm (0/1, below median)") replace nonumber noobs

* delete variables
drop p50_xx d_emtech_s d_emtech_f

*** loop through percentiles
foreach pct in 66 75 80 {
	bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(`pct')

	gen d_emtech_s = 0
	replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

	gen d_emtech_f = 0
	replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.

	* run reg
	reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
	test d_emtech_s = d_emtech_f
	local p = r(p)
	local f = r(F)
	outreg2 using CAR_success_fail_pt_val_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", `pct') adjr2 nocons tex
	* Table 1 rows: ET investment successful/unsuccessful firm (top quintile / bottom four quintiles)
	if `pct' == 80 {
		estpost tabstat d_emtech_s d_emtech_f, statistics(n mean p50 sd) columns(statistics)
		esttab using "Summary_statistics_firm_success.tex", cells("count(fmt(%12.0fc)) mean(fmt(%12.3fc)) p50(fmt(%12.3fc)) sd(fmt(%12.3fc))") coeflabels(d_emtech_s "ET investment successful firm (0/1, top quintile)" d_emtech_f "ET investment unsuccessful firm (0/1, bottom four quintiles)") append nonumber noobs
	}
	* delete variables
	drop p50_xx d_emtech_s d_emtech_f
	
}

drop tar_var



************** patent citation -- 3Y   (Table IA.6, Panel B)
* define variable used to classify
gen tar_var = pt_n_cit_em_12q

* get percentile of each year
bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(50)

* generate dummy for succssful and failed firms
gen d_emtech_s = 0
replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

gen d_emtech_f = 0
replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.


* run reg
reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_emtech_s = d_emtech_f
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail_pt_cit_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", 50) adjr2 nocons tex

* delete variables
drop p50_xx d_emtech_s d_emtech_f

*** loop through percentiles
foreach pct in 66 75 80 {
	bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(`pct')

	gen d_emtech_s = 0
	replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

	gen d_emtech_f = 0
	replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.

	* run reg
	reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
	test d_emtech_s = d_emtech_f
	local p = r(p)
	local f = r(F)
	outreg2 using CAR_success_fail_pt_cit_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", `pct') adjr2 nocons tex
	* delete variables
	drop p50_xx d_emtech_s d_emtech_f
	
}

drop tar_var




************** patent number -- 3Y   (Table IA.6, Panel A)
* define variable used to classify
gen tar_var = pt_n_num_emtech_inv_12q

* get percentile of each year
bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(50)

* generate dummy for succssful and failed firms
gen d_emtech_s = 0
replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

gen d_emtech_f = 0
replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.


* run reg
reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
test d_emtech_s = d_emtech_f
local p = r(p)
local f = r(F)
outreg2 using CAR_success_fail_pt_num_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", 50) adjr2 nocons tex

* delete variables
drop p50_xx d_emtech_s d_emtech_f

*** loop through percentiles
foreach pct in 66 75 80 {
	bysort quarter_event: egen p50_xx = pctile(tar_var) if d_freq_90_t3_inv_electra == 1, p(`pct')

	gen d_emtech_s = 0
	replace d_emtech_s = 1 if d_freq_90_t3_inv_electra == 1 & tar_var >= p50_xx & tar_var!=. & p50_xx!=.

	gen d_emtech_f = 0
	replace d_emtech_f = 1 if d_freq_90_t3_inv_electra == 1 & tar_var < p50_xx & tar_var!=. & p50_xx!=.

	* run reg
	reghdfe car_1_1_p d_emtech_s d_emtech_f ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
	test d_emtech_s = d_emtech_f
	local p = r(p)
	local f = r(F)
	outreg2 using CAR_success_fail_pt_num_firm, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) addstat("F (β_s = β_f)", `f', "p-value (β_s = β_f)", `p', "percentile", `pct') adjr2 nocons tex
	* delete variables
	drop p50_xx d_emtech_s d_emtech_f
	
}

drop tar_var


***************************************************************************************
**** Table 8, Panel A: Cross-sectional analysis, all calls (ET INVESTMENT x firm-level ranks)
***************************************************************************************
* ranks within each year-quarter over all calls
egen group_size = xtile(size) if size !=., n(4) by(quarter_event)
label variable group_size "Group(Size)"
replace group_size = group_size - 1
tab group_size

egen group_numanalysts = xtile(numest) if numest!=., n(4) by(quarter_event)
label variable group_numanalysts "Group(#Analysts)"
replace group_numanalysts = group_numanalysts - 1
tab group_numanalysts

egen group_numinstinv = xtile(numinstinv) if numinstinv!=., n(4) by(quarter_event)
label variable group_numinstinv "Group(#InstInv)"
replace group_numinstinv = group_numinstinv - 1
tab group_numinstinv

egen group_da = xtile(da_kothari) if da_kothari!=., n(4) by(quarter_event)
label variable group_da "Group(DiscAccruals)"
replace group_da = group_da - 1
tab group_da

egen group_restat = xtile(pred) if pred!=., n(4) by(quarter_event)
label variable group_restat "Group(ReStat)"
replace group_restat = group_restat - 1
tab group_restat

egen group_innovation = xtile(s_innovation) if s_innovation!=., n(4) by(quarter_event)
label variable group_innovation "Group(Innovation)"
replace group_innovation = group_innovation - 1
tab group_innovation



*** CAR -- dummy
reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p i.d_freq_90_t3_inv_electra##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

* ranks are redefined below within calls with ET investment references
drop group_size group_numanalysts group_numinstinv group_da group_restat group_innovation


***************************************************************************************
**** Cross-sectional ranks within calls with ET investment references (Tables 8-11, IA.7-IA.9)
***************************************************************************************
egen group_size = xtile(size) if size !=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_size "Group(Size)"
replace group_size = group_size - 1
tab group_size

egen group_numanalysts = xtile(numest) if numest!=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_numanalysts "Group(#Analysts)"
replace group_numanalysts = group_numanalysts - 1
tab group_numanalysts

egen group_numinstinv = xtile(numinstinv) if numinstinv!=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_numinstinv "Group(#InstInv)"
replace group_numinstinv = group_numinstinv - 1
tab group_numinstinv

egen group_da = xtile(da_kothari) if da_kothari!=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_da "Group(DiscAccruals)"
replace group_da = group_da - 1
tab group_da

egen group_restat = xtile(pred) if pred!=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_restat "Group(ReStat)"
replace group_restat = group_restat - 1
tab group_restat

egen group_innovation = xtile(s_innovation) if s_innovation!=. & d_freq_90_t3_inv_electra == 1, n(4) by(quarter_event)
label variable group_innovation "Group(Innovation)"
replace group_innovation = group_innovation - 1
tab group_innovation


***************************************************************************************
**** Table 8, Panel B: Cross-sectional analysis, calls with ET investment references (ET INVESTMENT INTENSITY)
***************************************************************************************
*** CAR -- continous 
reghdfe car_1_1_p et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using car_firm_cuts_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table 9 and Table 10: Related-technology patents (market value), exploitative vs. exploratory
***************************************************************************************
*** Market Value of Patenting Application -- 1 Year --Specific
sum pt_n_ap_val_emtech_inv_4q,d

reghdfe pt_n_ap_val_emtech_inv_4q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


****** Exploitative patent or not
*** Market Value of Patenting Application -- 1 Year -- Exploitative
sum pt_n_ap_val_em_4q_exp,d

reghdfe pt_n_ap_val_em_4q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** Market Value of Patenting Application -- 1 Year -- Exploratory
sum pt_n_ap_val_em_4q_no_exp,d

reghdfe pt_n_ap_val_em_4q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_val_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex




*** Market Value of Granted Patents -- 3Y --Specific
sum pt_n_val_emtech_inv_12q,d

reghdfe pt_n_val_emtech_inv_12q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


****** Exploitative patent or not
*** Market Value of Granted Patents -- 3Y -- Exploitative
sum pt_n_val_em_12q_exp,d

reghdfe pt_n_val_em_12q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



*** Market Value of Granted Patents -- 3Y -- Exploratory
sum pt_n_val_em_12q_no_exp,d

reghdfe pt_n_val_em_12q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_val_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table 11: Related-technology job postings
***************************************************************************************
*** Probability of job postings -- 1 Year -- Specific
sum d_jp_num_emtech_inv_4q,d

reghdfe d_jp_num_emtech_inv_4q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe d_jp_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & eventdate_est>=20100101 & eventdate_est<=20200811, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using job_postings_number_firm_cuts, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table IA.3: Immediate volume reaction (CAV)
***************************************************************************************
sum cnav_dol_adj,d

*** Regression CAR with dummy -- 90 & t3
reghdfe cnav_dol_adj d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, noabsorb vce(cluster permno quarter_event)
outreg2 using CAV_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label adjr2 nocons 

reghdfe cnav_dol_adj d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, absorb(permno) vce(cluster permno quarter_event)
outreg2 using CAV_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$) adjr2 nocons 


reghdfe cnav_dol_adj d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAV_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 


reghdfe cnav_dol_adj d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAV_base, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table IA.4: Role of sentiment toward technologies
***************************************************************************************
label variable st_m1_pos_std "EmTech-Positive (Std, Model1)"
label variable st_m1_neg_std "EmTech-Negative (Std, Model1)"
label variable st_m1_sentiment_std "EmTech-Sentiment (Std, Model1)"

label variable st_m2_pos_std "EmTech-Positive (Std, Model2)"
label variable st_m2_neg_std "EmTech-Negative (Std, Model2)"
label variable st_m2_sentiment_std "EmTech-Sentiment (Std, Model2)"

** sentiment of EmTech as well
* model 1
sum st_m1_pos_std st_m1_neg_std st_m1_sentiment_std,d

reghdfe car_1_1_p st_m1_pos_std st_m1_neg_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_sentiment_emtech, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p st_m1_sentiment_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_sentiment_emtech, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


* model 2
sum st_m2_pos_std st_m2_neg_std st_m2_sentiment_std,d

reghdfe car_1_1_p st_m2_pos_std st_m2_neg_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m2_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_sentiment_emtech, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_1_p st_m2_sentiment_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m2_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_sentiment_emtech, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Table IA.5: Robustness (Panels A-B: dictionaries; C: windows; D: industries)
***************************************************************************************
**** Robustness -- threshold
label variable d_freq_80_t3_inv_electra "EmTech(80)"
label variable d_freq_85_t3_inv_electra "EmTech(85)"
label variable d_freq_95_t3_inv_electra "EmTech(95)"

reghdfe car_1_1_p d_freq_80_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_80_t3_electra, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_electra, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_85_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_85_t3_electra, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_electra, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_95_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_95_t3_electra, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_electra, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


**** Robustness -- Model
label variable d_freq_80_t3_inv_mpnet "EmTech(80) -- Mpnet"
label variable d_freq_85_t3_inv_mpnet "EmTech(85) -- Mpnet"
label variable d_freq_95_t3_inv_mpnet "EmTech(95) -- Mpnet"

reghdfe car_1_1_p d_freq_80_t3_inv_mpnet ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_80_t3_mpnet, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_mpnet, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_85_t3_inv_mpnet ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_85_t3_mpnet, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_mpnet, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_95_t3_inv_mpnet ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_95_t3_mpnet, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_threshold_mpnet, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



**** Robustness -- timing
label variable d_freq_90_t1_inv_electra "EmTech(t)"
label variable d_freq_90_t2_inv_electra "EmTech(t-1,t)"


reghdfe car_1_1_p d_freq_90_t1_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_90_t1_electra, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_timing, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_90_t2_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_90_t2_electra, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_timing, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


**** Robustness -- industry classification
gen sic_2d = floor(sic/100)
gen sic_3d = floor(sic/10)

gen naics_2d = real(substr(string(naics),1,2))
gen naics_3d = real(substr(string(naics),1,3))

reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno sic_2d#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_ind, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, SIC2d-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno sic_3d#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_ind, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, SIC3d-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno naics_2d#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_ind, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, NAICS2d-YQ FE, $\checkmark$) adjr2 nocons 

reghdfe car_1_1_p d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno naics_3d#quarter_event) vce(cluster permno quarter_event)
outreg2 using robust_CAR_ind, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, NAICS3d-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Tables IA.7-IA.9: Patent numbers and citations, exploitative vs. exploratory
***************************************************************************************
*** Number of Patenting Application -- 1 Year --Specific
sum pt_n_ap_num_emtech_inv_4q,d

reghdfe pt_n_ap_num_emtech_inv_4q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_emtech_inv_4q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex





****** Exploitative patent or not
*** Number  of Patenting Application -- 1 Year -- Exploitative
sum pt_n_ap_num_em_4q_exp,d

reghdfe pt_n_ap_num_em_4q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** Number  of Patenting Application -- 1 Year -- Exploratory
sum pt_n_ap_num_em_4q_no_exp,d

reghdfe pt_n_ap_num_em_4q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_num_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



*** Number of Granted Patents -- 3Y --Specific -- Raw Number
sum pt_n_num_emtech_inv_12q,d

reghdfe pt_n_num_emtech_inv_12q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_emtech_inv_12q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



****** Exploitative patent or not
*** Number of Granted Patents -- 3Y -- Exploitative
sum pt_n_num_em_12q_exp,d


reghdfe pt_n_num_em_12q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



*** Number of Granted Patents -- 3Y -- Exploratory
sum pt_n_num_em_12q_no_exp,d

reghdfe pt_n_num_em_12q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_num_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_num, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex















***************************************************************************************
**** Patent Citations
***************************************************************************************
*** Citations of Patenting Application -- 1 Year --Specific
sum pt_n_ap_cit_em_4q,d

reghdfe pt_n_ap_cit_em_4q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex





****** Exploitative patent or not
*** Citations of Patenting Application -- 1 Year -- Exploitative
sum pt_n_ap_cit_em_4q_exp,d

reghdfe pt_n_ap_cit_em_4q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** Citations of Patenting Application -- 1 Year -- Exploratory
sum pt_n_ap_cit_em_4q_no_exp,d

reghdfe pt_n_ap_cit_em_4q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_ap_cit_em_4q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if d_freq_90_t3_inv_electra==1 & patent_record==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_ap_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex




*** Citations of Granted Patents -- 3Y --Specific
sum pt_n_cit_em_12q,d

reghdfe pt_n_cit_em_12q et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_spe_firm_cuts_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


****** Exploitative patent or not
*** Citations of Granted Patents -- 3Y -- Exploitative
sum pt_n_cit_em_12q_exp,d


reghdfe pt_n_cit_em_12q_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



*** Citations of Granted Patents -- 3Y -- Exploratory
sum pt_n_cit_em_12q_no_exp,d

reghdfe pt_n_cit_em_12q_no_exp et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_size ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numanalysts ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_numinstinv ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_da ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_restat ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe pt_n_cit_em_12q_no_exp c.et_freq_90_t3_inv_electra_std##c.group_innovation ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex if eventdate_est<=20201231 & patent_record==1 & d_freq_90_t3_inv_electra==1, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using patent_gt_emtech_no_exp_pt_cite, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


***************************************************************************************
**** Figures IA.1 and IA.2: Alternative and pre-event CAR windows
***************************************************************************************
***********************
*** Pre-trend CAR
***********************
*** Dummy
reghdfe car_14_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_12_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_10_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_8_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_6_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_5_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_4_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_dummy_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** continous
reghdfe car_14_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_12_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_10_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_8_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_6_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_5_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_4_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_pre_trend_continous_n1, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex



***********************
*** Alternative windows -- CAR
***********************
*** Dummy
reghdfe car_5_5 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_3_3 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_2_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_1 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_2 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_3 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_5 d_freq_90_t3_inv_electra ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_dummy, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** continous
reghdfe car_5_5 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) replace label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_3_3 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_2_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_1_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_1 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_2 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_3 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex

reghdfe car_0_5 et_freq_90_t3_inv_electra_std ue mavg_return accruals size earnvol mtb leverage rd_at rd_textual tech_textual per_uncertainty st_m1_ex, absorb(permno ff48#quarter_event) vce(cluster permno quarter_event)
outreg2 using CAR_alt_windown_continous, stats(coef tstat) bdec(3) rdec(3) tdec(2) append label addtext(Firm FE, $\checkmark$, Industry-YQ FE, $\checkmark$) adjr2 nocons tex


*** Close log file
log close
translate "$OUT/regression_log.smcl" "$OUT/regression_log.pdf", replace
cd "$ROOT"
