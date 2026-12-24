/* =====================================================================
   Earnings surprise (Earnings surprise, # Analysts)
   Adapted from WRDS's sample programs for standardized unexpected earnings
   (sue.sas, cibeslink.sas, ibes_sample.sas; method of Livnat and Mendenhall, 2006).
   Run on WRDS on June 11, 2024. The dataset comp_final was exported as
   Earnings_Surprises_20240611.csv. Used: sue3 (Earnings surprise) and
   numest (number of analysts). Only the part of the program that was run
   is included.
   ===================================================================== */




%let wrds = wrds.wharton.upenn.edu 4016;
options comamid=TCP;
signon wrds username=_prompt_;

libname ibes '/wrds/ibes/sasdata' server=wrds; 
libname crsp '/wrds/crsp/sasdata/a_stock' server=wrds; 
libname comp '/wrds/comp/sasdata/d_na' server=wrds;
libname sec '/wrds/comp/sasdata/d_na/security' server=wrds; /* For security data in comp */

libname emtech "<local folder>";
libname tmp "<local folder>\tmp";

/*Load all the tickers available at iclink*/

data tickers;
set emtech.iclink20240611;
keep ticker;
run;

proc sort data = tickers nodupkey;
by ticker;
run;



*signoff;

***********************************;
* MAIN BODY OF THE PROGRAM        *;
***********************************;

*RSUBMIT;

options errors=1 noovp;
options nocenter ps=max ls=78;
options mprint source nodate symbolgen macrogen;
options msglevel=i;

rsubmit;
libname mine '<WRDS home directory>'; 				*define a home directory on WRDS;

%let begindate='01jan2000'd; 					*start calendar date of fiscal period end;
%let enddate='31dec2022'd; 					*end calendar date of fiscal period end;

* variables to extract from Compustat;
%let comp_list= gvkey fyearq fqtr conm datadate rdq epsfxq epspxq prccq ajexq spiq cshoq cshprq cshfdq rdq saleq atq fyr consol indfmt datafmt popsrc datafqtr;

* variables to extract from IBES;
%let ibes_vars= ticker value fpedats anndats revdats measure fpi estimator analys pdf usfirm;

* IBES filters;
%let ibes_where1=where=(measure='EPS' and fpi in ('6','7') and &begindate<=fpedats<=&enddate);
%let ibes_where2=where=(missing(repdats)=0 and missing(anndats)=0 and 0<intck('day',anndats,repdats)<=90);

* timing and primary filters for Compustat Xpressfeed;
%let comp_where=where=(fyr>0 and (saleq>0 or atq>0) and consol='C' and popsrc='D' and indfmt='INDL' and datafmt='STD' and missing(datafqtr)=0);

* filter from LM (2006):
- earnings announcement date is reported in Compustat
- the price per share is available from Compustat as of the end of the fiscal quarter and is greater than $1
- the market (book) value of equity at the fiscal quarter end is available and is larger than $5 mil;
%let LM_filter=(missing(rdq)=0 and prccq>1 and mcap>5.0);

/** define a set of auxiliary macros;*/
/*%include '/wrds/ibes/samples/cibeslink.sas';*/
/*%include '/wrds/ibes/samples/ibes_sample.sas';*/
/*%include '/wrds/comp/samples/sue.sas';*/
/*%include '/wrds/ibes/samples/iclink.sas'; 			*build CRSP-IBES permno-ticker link;*/

proc datasets library=work; delete comp_final1 comp_final2 comp_final3;
run;

rsubmit;
proc upload infile='<local folder>\IBES_tickers_20240611.txt' outfile='<WRDS home directory>/tickers.txt';
run;

/*rsubmit;*/
/*proc upload data = emtech.link_ccm_20210809 out = mine.ccmxpf_linktable; */
/*run;*/

* CIBESLINK macro will create a linking table CIBESLNK between IBES ticker and Compustat GVKEY
* based on IBES ticker-CRSP permno (ICLINK) and CCM CRSP permno - Compustat GVKEY (CSTLINK2) link;
*%CIBESLINK (begdt=&begindate, enddt=&enddate);

%MACRO CIBESLINK (begdt=,enddt=);
	%let begdt = &begdt; 
	%let enddt = &enddt;

	proc sort data = emtech.link_ccm_20210809 out=lnk;
	where linktype in ("LU", "LC" /*,"LD", "LF", "LN", "LO", "LS", "LX"*/)  and 
	/*	usedflag=1 and*/ /*Remove this b/c new link table not have usedflag variable*/
	linkprim in ('P','C','J') and /* keep primary and secondary links ==> we include secondary in case some matched PERMNO are the secondary ones*/
	(year(&enddt)+1>=year(linkdt) or linkdt=.B) and
	(year(&begdt)-1<=year(linkenddt) or linkenddt=.E);
	by gvkey linkdt;
	run;

	/*Creating GVKEY-TICKER link for CRSP firms, call it CIBESLNK*/
	proc sql; 
	create table lnk1 (drop=permno score where=(missing(ticker)=0))
		as select *
	from lnk (keep=gvkey lpermno lpermco linkdt linkenddt) as a left join emtech.iclink20240611 (keep=ticker permno score where=(score in (0,1,2))) as b
	on a.lpermno=b.permno; /* mine.iclink changes to emtech.iclink20240611 */
	quit;

	proc sort data=lnk1; 
	by gvkey ticker linkdt;
	run;

	data fdate ldate; set lnk1;
	by gvkey ticker;
	if first.ticker then output fdate;
	if last.ticker then output ldate;
	run;

	data temp; 	merge 
		fdate (keep=gvkey ticker linkdt rename=(linkdt=fdate)) 
		ldate (keep=gvkey ticker linkenddt rename=(linkenddt=ldate));
	by gvkey ticker;
	run;

	/*Check for duplicates*/
	data dups nodups; set temp;
	by gvkey ticker;
	if first.gvkey=0 or last.gvkey=0 then output dups;
	if not (first.gvkey=0 or last.gvkey=0) then output nodups;
	run;

	proc sort data=dups; 
	by gvkey fdate ldate ticker;
	run;	

	data dups (where=(flag ne 1)); 
	set dups;
	by gvkey;
	if first.gvkey=0 and (fdate<=lag(ldate) or lag(ldate)=.E) then flag=1;
	run;

	/*CIBESLNK contains gvkey-ticker links over non-overlapping time periods*/
	data emtech.cibeslnk; 
	set nodups dups (drop=flag);
	run;

	proc sql; drop table nodups, dups, fdate, ldate, lnk1; quit;

%MEND;

%CIBESLINK (begdt=&begindate, enddt=&enddate);

* Read in IBES tickers from the specified file stored in the user's home director on WRDS;
rsubmit;
filename input '<WRDS home directory>/tickers.txt';
data tickers;
   infile input;
   informat ticker $6.;
   input @1 ticker;
run;

* Macro IBES_SAMPLE extracts the estimates from IBES Unadjusted file based on the user-provided
* input (SAS set tickers), links them to IBES actuals, puts estimates and actuals on the same basis
* by adjusting for stock splits using CRSP adjustment factor and calculates the median/mean/dispersion of analyst
* forecasts made in the 90 days prior to the earnings announcement date. Outputs file MEDEST into work directory;
%MACRO IBES_SAMPLE (infile=, ibes1_where=, ibes2_where=, ibes_var=);
	
	proc sql; 
	create table ibes (drop=measure fpi)
        as select *
	from ibes.detu_epsus (&ibes1_where keep=&ibes_var) as a, &infile as b                                              
    where a.ticker=b.ticker
    order by a.ticker, fpedats, estimator, analys, anndats, revdats;
	quit;

	* Select the last estimate for a firm within broker-analyst group;     
	data ibes; set ibes;
	by ticker fpedats estimator analys;
	if last.analys;
	run;

	* How many estimates are reported on primary/diluted basis?;
	proc sql; 
		create table ibes 
	    	as select a.*, sum(pdf='P') as p_count, sum(pdf='D') as d_count
	    from ibes as a
	    group by ticker, fpedats;

		* a. Link unadjusted estimates with unadjusted actuals and CRSP permnos;
		* b. Adjust report and estimate dates to be CRSP trading days;
        create table ibes1 (&ibes2_where)
		as select a.*, b.anndats as repdats, b.value as act, c.permno,
		case when weekday(a.anndats)=1 then intnx('day',a.anndats,-2)                  
		     when weekday(a.anndats)=7 then intnx('day',a.anndats,-1) 
			 else a.anndats	end as estdats1,
		case when weekday(b.anndats)=1 then intnx('day',b.anndats,1)                  
		     when weekday(b.anndats)=7 then intnx('day',b.anndats,2) 
			 else b.anndats end as repdats1
		from ibes as a, ibes.actu_epsus as b, emtech.iclink20240611 as c
		where a.ticker=b.ticker and a.fpedats=b.pends and a.usfirm=b.usfirm and b.pdicity='QTR' and b.measure='EPS' and a.ticker=c.ticker and c.score in (0,1,2);

		* Making sure that estimates and actuals are on the same basis;
                        
		* 1. retrieve CRSP cumulative adjustment factor for IBES report and estimate dates;
        create table adjfactor
       		as select distinct a.*
        from crsp.dsf (keep=permno date cfacshr) as a, ibes1 as b
        where a.permno=b.permno and (a.date=b.estdats1 or a.date=b.repdats1);

		* 2. if adjustment factors are not the same, adjust the estimate to be on the same basis with the actual;
        create table ibes1
        	as select distinct a.*, b.est_factor, c.rep_factor, 
        case when (b.est_factor ne c.rep_factor) and missing(b.est_factor)=0 and missing(c.rep_factor)=0 
													then (rep_factor/est_factor)*value else value end as new_value
        from ibes1 as a, adjfactor (rename=(cfacshr=est_factor)) as b, adjfactor (rename=(cfacshr=rep_factor)) as c 
        where (a.permno=b.permno and a.estdats1=b.date) and (a.permno=c.permno and a.repdats1=c.date);

	quit;

	* Make sure the last observation per analyst is included;
	proc sort data=ibes1; 
	by ticker fpedats estimator analys anndats revdats;
	run;

	data ibes1; set ibes1; by ticker fpedats estimator analys;
	if last.analys;
	run;

	* Compute the median forecast based on estimates in the 90 days prior to the report date;
	proc means data=ibes1 noprint;
	by ticker fpedats;
	var new_value;                         			* new_value is the estimate appropriately adjusted;
	output out= medest (drop=_type_ _freq_)         
	median=medest n=numest std=dispersion;			* SUBJECT TO CHANGE: medest = MEDIAN or MEAN;
	run;

	* Merge median estimates with ancillary information on permno, actuals and report dates;
	* Determine whether most analysts are reporting estimates on primary or diluted basis;
	* following the methodology outlined in Livnat and Mendenhall (2006);
	proc sql; create table medest 
	as select distinct a.*, b.repdats, b.act, b.permno,
	case when p_count>d_count then 'P' 
	     when p_count<=d_count then 'D' 
	end as basis                                                                             
	from medest as a left join ibes1 as b
	on a.ticker=b.ticker and a.fpedats=b.fpedats;
	quit;

	proc sql; 
	drop table ibes, ibes1;
	quit;

%MEND;

%IBES_SAMPLE (infile=tickers, ibes1_where=&ibes_where1, ibes2_where=&ibes_where2, ibes_var=&ibes_vars);

* COMPUSTAT EXTRACT;
proc sql;
   create table gvkeys
   as select a.*
   from emtech.cibeslnk as a, tickers as b
   where a.ticker=b.ticker; *use CIBESLNK table to link IBES Ticker and GVKEY;

   create table comp (drop=consol indfmt datafmt popsrc)
   as select a.*, cshoq*prccq as mcap
   from comp.fundq (keep=&comp_list &comp_where) as a,
   gvkeys as b
   where a.gvkey=b.gvkey;

   create table comp
   as select *
   from comp a left join
   (select distinct gvkey,ibtic from sec.security /*change comp.security to sec.security, both from comp, change path*/
   (where=(missing(ibtic)=0))) b
   on a.gvkey=b.gvkey;
quit;

* Create calendar date of fiscal period end in Compustat extract;
data comp; set comp;
if (1<=fyr<=5) then date_fyend=intnx('month',mdy(fyr,1,fyearq+1),0,'end');
else if (6<=fyr<=12) then date_fyend=intnx('month',mdy(fyr,1,fyearq),0,'end');
fqenddt=intnx('month',date_fyend,-3*(4-fqtr),'end');
format fqenddt date9.;
drop date_fyend;
run;

* a) Link Gvkey with Lpermno;
proc sql;
	create table comp1
	as select a.*, b.lpermno
	from comp (where=(&begindate<=fqenddt<=&enddate)) as a left join lnk as b
	on a.gvkey=b.gvkey and ((b.linkdt<=a.fqenddt <=b.linkenddt) or (b.linkdt<=a.fqenddt and b.linkenddt=.E) or (b.linkdt=.B and a.fqenddt <=b.linkenddt)); /*remove usedflag=1 since no this variable in new link data, code in http://www.bhwang.com/txt/Earnings-Surprise-Code.txt also not contain this usedflag*/

   	* b) Link Gvkey with IBES Ticker;
	create table comp1
	as select a.*, b.ticker
	from comp1 as a left join emtech.cibeslnk as b
	on a.gvkey=b.gvkey and ((b.fdate<=a.fqenddt <=b.ldate) or (b.fdate<=a.fqenddt and b.ldate=.E) or (b.fdate=.B and a.fqenddt <=b.ldate));

	* c) Link IBES analysts' expectations (MEDEST), IBES report dates (repdats)
	* and actuals (act) with Compustat data;
	create table comp1
	as select a.*, b.medest, b.numest, b.dispersion, b.repdats, b.act, b.basis
	from comp1 as a left join medest as b
	on a.ticker=b.ticker and year(a.fqenddt)*100+month(a.fqenddt)=year(b.fpedats)*100+month(b.fpedats);

quit;

* remove fully duplicate records and pre-sort;
proc sort data=comp1 noduprec; by _all_;run;
proc sort data=comp1; by gvkey fyearq fqtr;run;

* Macro SUE calculates standardized earnings surprises SUE1, SUE2, SUE3
* and outputs datasets comp_final&k into the work directory;
/*Load SUE Macro, checked with https://github.com/jblocher/sas_util/blob/master/sue.sas*/
%MACRO SUE (method=, input=);
/* Process Compustat Data on a seasonal year-quarter basis*/
%local i;
%do i=1 %to 4;
proc sort data=&input (where=(fqtr=&i)) out=qtr;
	by gvkey fyearq fqtr;
run;

data qtr; set qtr;
	by gvkey fyearq;
	%if &method=1 %then 
	 %do;
	 	lageps_p=lag(epspxq);lageps_d=lag(epsfxq);lagadj=lag(ajexq);
		if first.gvkey then do; lageps_p=.;lageps_d=.;lagadj=.;end;
		select (basis);
	 	when ('P') do; actual=epspxq/ajexq; expected=lageps_p/lagadj;end;
		when ('D') do; actual=epsfxq/ajexq; expected=lageps_d/lagadj;end;
		otherwise do; actual=epspxq/ajexq; expected=lageps_p/lagadj;end;
		end;
		drop lageps_p lageps_d lagadj;
		deflator=prccq/ajexq;
	%end;%else;
	%if &method=2 %then 
	 %do;
	 	lageps_p=lag(epspxq);lagshr_p=lag(cshprq);lagadj=lag(ajexq);
		lageps_d=lag(epsfxq);lagshr_d=lag(cshfdq);lagspiq=lag(spiq);
		if first.gvkey then do; lageps_p=.;lageps_d=.;lagshr_p=.;
								lagshr_d=.;lagadj=.;lagspiq=.;end;
		select (basis);
   		when ('P') do; actual=sum(epspxq,-0.65*spiq/cshprq)/ajexq; expected=sum(lageps_p,-0.65*lagspiq/lagshr_p)/lagadj;end;
		when ('D') do; actual=sum(epsfxq,-0.65*spiq/cshfdq)/ajexq; expected=sum(lageps_d,-0.65*lagspiq/lagshr_d)/lagadj;end;
		otherwise do; actual=sum(epspxq,-0.65*spiq/cshprq)/ajexq; expected=sum(lageps_p,-0.65*lagspiq/lagshr_p)/lagadj;end;
		end;
		drop lageps_p lagshr_p lagadj lageps_d lagshr_d lagspiq;
		deflator=prccq/ajexq;
		%end;%else;
	%if &method=3 %then 
	 %do;
		actual=act;
		expected=medest;
		deflator=prccq;
	 %end;
	sue&method=(actual-expected)/deflator;
	format sue&method percent7.4;
run;

proc append base=comp_final&method data=qtr;run;
proc sql; drop table qtr;quit;
%end;

proc sort data=comp_final&method; by gvkey fyearq fqtr;run;
%MEND;


%MACRO Allsurprises;
   %do k=1 %to 3;
   %SUE (method=&k, input=comp1);
   %end;
%mend;
%Allsurprises;

* Merge all of the results together to get a dataset containing SUE1 , SUE2
* and SUE3 for all relevant (GVKEY-Report date) pairs;
data comp_final;
merge comp_final1 (drop=deflator) comp_final2 (keep=gvkey fyearq fqtr sue2) comp_final3 (keep=gvkey fyearq fqtr sue3 deflator);
by gvkey fyearq fqtr;
label fqenddt = 'Calendar date of fiscal period end';
/*keep ticker ibtic lpermno gvkey conm fyearq fqtr fyr fqenddt repdats rdq;*/
/*keep sue1 sue2 sue3 basis actual expected deflator act medest numest dispersion prccq mcap;*/
run;

proc sort data=comp_final; by gvkey descending fyearq descending fqtr;
run;

* Apply LM filter: Earnings report dates in Compustat and in IBES (if available) should not differ by more than one calendar day;
data comp_final;
set comp_final;
if &LM_filter and (((missing(sue1)=0 or missing(sue2)=0) and missing(repdats)=1) or (missing(repdats)=0 and abs(intck('day',repdats,rdq))<=1));
run;

/*rsubmit;*/
/*proc download data=comp_final out=emtech.comp_final;			*meanest - if consensus forecast based on mean;*/
/*run;*/


data emtech.comp_final;
set comp_final;
format sue1 BEST12.;
format sue2 BEST12.;
format sue3 BEST12.;
run;
/* We use emtech.comp_final as the output data to Earnings_Surprises_20240611.csv*/

ENDRSUBMIT;
