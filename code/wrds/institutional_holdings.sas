/* =====================================================================
   Institutional ownership (# Institutional Owners = numinstinv)
   Thomson Reuters 13F holdings (tfn.s34) on WRDS, run on November 14, 2024.
   Output exported as institutional_holding_20241114.csv; linked to calls by
   NCUSIP-PERMNO (CRSP) and the calendar quarter before the call.
   ===================================================================== */

%let wrds = wrds.wharton.upenn.edu 4016;
options comamid=TCP;
signon wrds username=_prompt_;

/*signoff;*/
/**/
/*RSUBMIT;*/
libname tfn '/wrds/tfn/sasdata/s34' server=wrds;


options errors=1 noovp;
options nocenter ps=max ls=78;
options mprint source nodate symbolgen macrogen;
options msglevel=i;

/* Gathering data from DSE NAMES */
%let wheretfncond = year(rdate) >= 1990;
%let tfnvars = cusip shrout1 stkcd mgrno rdate shares typecode country;
 
proc sql noprint;
create table tfn as
select a.* from tfn.s34(where =(&wheretfncond) keep = &tfnvars) as a;
quit;

proc download data=tfn out=work.tfn;
run;

ENDRSUBMIT;

data tfn1;
set tfn (where=(cusip ne '' and shrout1 ne 0));

*if stkcd in(1,2,7);
if mgrno in(12000,12120,18740,38330,49050,54360,57500,58150,58650,63600,63850,63895,66550,66610,66635,68830,83360,90803,93405) then ppf = 1; else ppf = 0;
year=year(rdate);
month=month(rdate);
mgrshrpc = ((100*shares)/(shrout1*1000000));

if mgrshrpc >=5 then mgrblock =1; else mgrblock = 0;
if mgrshrpc < 0 or mgrshrpc > 99 then delete;   *one manager owning more than 99% of the stock --> error;

keep cusip rdate year month mgrno ppf mgrshrpc mgrblock typecode; *country;

run;

proc sort data = tfn1 nodupkey;
by cusip year month mgrno;
run;

/*Compute the aggregate instituional shareholdings and also clean the data*/
proc sql noprint;
	create table s34sql as
	select cusip,year, month, numinstinv, totinstownpc, blockinstownpc, blockhold, numblockhold,
	instownpc_ppf, blockinstownpc_ppf, blockhold_ppf, numblockhold_ppf, 
	/*herfindahl index*/ sum((10000*mgrshrpc* mgrshrpc)/(totinstownpc*totinstownpc)) 	as instherf
	from(
		select  *,
		count(mgrno)				as numinstinv,
		sum(mgrshrpc)				as totinstownpc,
		sum(mgrshrpc*mgrblock)		as blockinstownpc,
		max(mgrblock)				as blockhold,
		sum(mgrblock)				as numblockhold,
		sum(mgrshrpc * ppf)   		as instownpc_ppf,
		sum(mgrshrpc*mgrblock*ppf)	as blockinstownpc_ppf,
		max(mgrblock * ppf)   		as blockhold_ppf,
		sum(mgrblock * ppf)			as numblockhold_ppf
		from tfn1
		group by cusip, year, month
	)
	group by cusip,year,month;
quit;

proc sort data = s34sql nodupkey;
by cusip year month;
run;

proc means data = s34sql mean min max;
var numinstinv totinstownpc blockinstownpc instownpc_ppf blockinstownpc_ppf;
run;

/* Filling up time series by carring-forward values to replace missing ones */
proc sql noprint;
	create table unique_years as
	select cusip, year
	from s34sql;
quit;

proc sort data = unique_years nodupkey;
by cusip year;
run;

data cusip_yearmonths;
set unique_years;
by cusip year;

do i = 1 to 12;
	month = i;
	output;
end;

drop i;
run;

proc sort data = cusip_yearmonths nodupkey;
by cusip year month;
run;

proc sql noprint;
create table s34_filled as
select *
from cusip_yearmonths as a left join s34sql as b
on a.cusip = b.cusip and a.year = b.year and a.month = b.month;
quit;

%macro fillMissing(dsetin = , dsetout = , varlist = , byvars = , lastbyvar = );

	%let j = 1;

	%let var = %scan(&varlist, &j);
	%do %while ("&var" ne "");

	data &dsetout(drop=prevval); set &dsetin;
	by &byvars;
	retain prevval;
	if first.&lastbyvar then prevval = .;
	if missing(&var)=0 then do;
	prevval = &var;
	*d_miss&var = 0;
	end; else do;
	&var = prevval;
	*d_miss&var = 1;
	end;

	%let j = %eval(&j+1);
	%let var = %scan(&varlist, &j);
	%end;

%mend fillMissing;


%let varlist = numinstinv totinstownpc blockinstownpc blockhold numblockhold instownpc_ppf blockinstownpc_ppf blockhold_ppf numblockhold_ppf instherf;
%let byvars = cusip;
%let lastbyvar = cusip;

%fillMissing(dsetin = s34_filled, dsetout = s34_filled, varlist = &varlist, byvars = &byvars, lastbyvar = &lastbyvar); run;

/* Keeping only quarterly data */
data s34_filled;
set s34_filled;
if month = 3 then qtr = 1;
else if month = 6 then qtr = 2;
else if month = 9 then qtr = 3;
else if month = 12 then qtr = 4;
if missing(qtr) then delete;
run;

proc sort data = s34_filled nodupkey;
by cusip year month;
run;

data s34_filled;
set s34_filled;
by cusip;
lag_numinstinv = lag1(numinstinv);
lag_totinstownpc = lag1(totinstownpc);
lag_blockinstownpc = lag1(blockinstownpc);
lag_instownpc_ppf = lag1(instownpc_ppf);
lag_blockinstownpc_ppf = lag1(blockinstownpc_ppf);

if first.cusip then do;
	lag_numinstinv = .;
	lag_totinstownpc = .;
	lag_blockinstownpc = .;
	lag_instownpc_ppf = .;
	lag_blockinstownpc_ppf = .;
end;
run;
/* Download s34_filled as institutional_holding_20241114.csv */
