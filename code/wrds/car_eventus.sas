/* =====================================================================
   Cumulative abnormal returns around earnings calls (WRDS Eventus)
   Authors' program, run on WRDS on October 29, 2024 (car_20241029.csv).

   Request file (emtech_eventus.txt): one line per earnings call with the
   CRSP PERMNO and the call date (eventdate_est), in the format Eventus expects.

   Settings: market model with the value-weighted market index (MM, value);
   estimation window of 255 trading days ending 91 days before the event
   (Est=-91 estlen=255), at least 15 returns (Minestn=15); event date moved to
   the next trading day when the call is on a non-trading day (autodate).

   Used in the paper: CAR[-1,+1] (dependent variable), and the alternative
   windows of Figure IA.1: [-5,+5], [-3,+3], [-2,+2], [0,+1], [0,+2], [0,+3],
   [0,+5], [-1,+2].
   The alternative windows mentioned in the paper that are not in the windows
   statement below, CAR[-1,+2] and the pre-event windows of Figure IA.2
   ([-4,-2], [-5,-2], [-6,-2], [-8,-2], [-10,-2], [-12,-2], [-14,-2]), are
   generated in the same way, by adding them to the windows statement.
   ===================================================================== */

/* Define shortcut to request file on WRDS Unix server. */
/* ~/ means use my home directory. */
/* Make WRDS shortcut be request as expected by Eventus. */
filename request '~/emtech_eventus.txt';
proc upload infile=pcreqst outfile=request; run;
/* Run the event study and write CAR for selected windows */
/* to temp SAS data set democar. Remove CusiPerm if the */
/* request file contains PERMNOs. */
/*Eventus;*/
/*Request CusiPerm AutoDate;*/
/*Windows (-10,3) (-5,+5) (-30,+30);*/
/*Evtstudy OutWin=work.democar;*/
/**/
eventus     page=wide;
request   autodate Est=-91 estlen=255 Minestn=15;
windows (-5,+5) (-3,+3) (-2,+2) (-1,+1) (0,1) (0,2) (0,3) (0,5);
evtstudy   pre=10 post=62 tail=1   value MM outwin=work.democar package=DG;
