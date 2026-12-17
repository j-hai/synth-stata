*! Tests for 0.0.9: outcome path and balance use unrounded weights.
*!
*! Every check is an assert. Success is the line "ALL 0.0.9 TESTS PASSED" at
*! the end of the log. Run from the repo root:
*!   /Applications/Stata/StataMP.app/Contents/MacOS/stata-mp -b do dev/04_rounding_tests.do

clear all
set more off
adopath ++ "`c(pwd)'/s"
adopath ++ "`c(pwd)'/l"
which synth

local spec beer(1984(1)1988) lnincome retprice age15to24 cigsale(1988) cigsale(1980) cigsale(1975)

mata:
void checkfit(real scalar unit) {
	real matrix W, F, T, Y, X
	real scalar rm
	W = st_matrix("W"); F = st_matrix("F"); T = st_matrix("T"); Y = st_matrix("Y")
	// the stored path reproduces the reported fit (1970-1988)
	rm = sqrt(mean((T[1..19] - Y[1..19]):^2))
	if (reldif(rm, st_matrix("R")[1,1]) > 1e-8) _error(9, "RMSPE mismatch")
	// unrounded weights sum to one; displayed weights are those weights rounded
	if (abs(sum(F[.,2]) - 1) > 1e-8) _error(9, "weights do not sum to one")
	if (max(abs(round(F[.,2], .001) - W[.,2])) > 1e-9) _error(9, "rounding mismatch")
	if (F[.,1] != W[.,1]) _error(9, "unit numbers differ")
	// path and balance from the raw data and the returned weights
	X = st_data(., "cigsale")
	if (max(abs(colshape(X, 31)[F[.,1], .]' * F[.,2] - Y)) > 1e-6) _error(9, "path mismatch")
}
end

foreach s in 3 11 22 36 {
	use "s/smoking.dta", clear
	quietly tsset state year
	quietly synth cigsale `spec', trunit(`s') trperiod(1989) keep(_keep_tmp) replace
	matrix W = e(W_weights)
	matrix F = e(W_weights_full)
	matrix R = e(RMSPE)
	matrix T = e(Y_treated)
	matrix Y = e(Y_synthetic)
	matrix B = e(X_balance)
	mata: checkfit(`s')
	* predictor balance for retprice (third predictor), averaged over 1970-88
	quietly collapse (mean) retprice if year < 1989, by(state)
	mkmat retprice, matrix(P)
	mata: st_numscalar("b", st_matrix("P")[st_matrix("F")[., 1]]' * st_matrix("F")[., 2])
	assert reldif(scalar(b), B[3, 2]) < 1e-6
	* keep() holds the same path
	use _keep_tmp, clear
	forvalues i = 1/31 {
		assert reldif(_Y_synthetic[`i'], Y[`i', 1]) < 1e-12
	}
	erase _keep_tmp.dta
}

* canonical example: values from dev/baseline_0.0-7.txt
use "s/smoking.dta", clear
quietly tsset state year
synth cigsale `spec', trunit(3) trperiod(1989)
matrix R = e(RMSPE)
assert reldif(R[1,1], 1.9432331649) < 1e-9

* nested optimization and unit names
decode state, generate(nm)
synth cigsale `spec', trunit(3) trperiod(1989) unitnames(nm) nested
matrix F = e(W_weights_full)
matrix W = e(W_weights)
assert "`: rownames F'" == "`: rownames W'"
matrix R = e(RMSPE)
matrix T = e(Y_treated)
matrix Y = e(Y_synthetic)
mata: checkfit(3)

display as result "ALL 0.0.9 TESTS PASSED"
