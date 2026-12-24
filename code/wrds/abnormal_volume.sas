/* =====================================================================
   Cumulative abnormal volume, CAV[-1,+1] (cnav_dol_adj)
   Authors' program. dsf is the CRSP daily stock file from WRDS (permno, date,
   prc, vol, shrout). Daily abnormal dollar volume: log(1 + |prc| x vol) minus
   its mean over trading days [t-70, t-11], divided by its standard deviation
   over the same days; CAV[-1,+1] is its sum over days -1, 0, +1, matched to
   calls on PERMNO and the call date. Used: cnav_dol_adj.
   ===================================================================== */

/*******************************************************
***************** DETRENDING APPROACH ******************
*******************************************************/

proc sort data = dsf nodupkey;
by permno date;
run;

data crsp_out;
set dsf;
by permno;

if missing(vol) or missing(prc) then delete;

log_volume = log(vol + 1);
lag_vol = lag11(log_volume);

log_dolvolume = log(abs(prc)*vol + 1);
lag_dolvol = lag11(log_dolvolume);

lag_permno = lag11(permno);

log_turnover = log(vol/shrout + 0.00000255);
lag_turnover = lag11(log_turnover);

if permno ~= lag_permno then do;
	lag_vol = .;
	lag_dolvol = .;
	lag_turnover = .;
end;
run;

proc expand data = crsp_out out = crsp_out;
convert lag_vol = moving_vol / method = none transformout = (movave 60);
convert lag_vol = moving_std / method = none transformout = (movstd 60);

convert lag_dolvol = moving_dolvol / method = none transformout = (movave 60);
convert lag_dolvol = moving_dolstd / method = none transformout = (movstd 60);

convert lag_turnover = moving_tovol / method = none transformout = (movave 60);
convert lag_turnover = moving_tostd / method = none transformout = (movstd 60);
by permno;
run;


data crsp_out;
set crsp_out;
nav_adj = (log_volume - moving_vol)/moving_std;
nav = (log_volume - moving_vol);

nav_dol_adj = (log_dolvolume - moving_dolvol)/moving_dolstd;
nav_dol = (log_dolvolume - moving_dolvol);

nato_adj = (log_turnover - moving_tovol)/moving_tostd;
nato = log_turnover - moving_tovol;
run;

proc expand data = crsp_out out = crsp_out;
convert nav = cnav / method = none transformout = (nomiss cmovsum 3);
convert nav_adj = cnav_adj / method = none transformout = (nomiss cmovsum 3);

convert nav_dol = cnav_dol / method = none transformout = (nomiss cmovsum 3);
convert nav_dol_adj = cnav_dol_adj / method = none transformout = (nomiss cmovsum 3);

convert nato = cnato / method = none transformout = (nomiss cmovsum 3);
convert nato_adj = cnato_adj / method = none transformout = (nomiss cmovsum 3);
by permno;
run;

/******************************************************************
	-- IMPORTING DATA
*********************************************************************/

proc import datafile = "earnings_calls_for_reg_sample.dta"  /* the earnings calls: permno, eventdate_est */
out = ecc_reg_data
dbms = dta replace;
quit;

data ecc_reg_data;
set ecc_reg_data;
year = int(eventdate_est/10000);
month_day = (eventdate_est - year*10000);
month = int(month_day/100);
day = (month_day - month*100);
ecc_date = mdy(month,day,year);
format ecc_date date9.;
run;

proc sql noprint;
	create table ecc_reg_cav as
	select a.*, b.cnav, b.cnav_adj, b.cnav_dol, b.cnav_dol_adj, b.cnato, b.cnato_adj
	from ecc_reg_data as a left join crsp_out as b
	on a.permno = b.permno and a.ecc_date = b.date;
quit;

proc export data = ecc_reg_cav
outfile = "earnings_calls_cav.csv"
dbms = csv replace;
quit;