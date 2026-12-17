function q = quantil_ohne_nan(v, p)
%QUANTIL_OHNE_NAN  Empirisches Quantil (p zwischen 0 und 1), NaN ignoriert.
%   Ohne Statistics Toolbox (prctile/quantile werden nicht benoetigt).
%   Lineare Interpolation zwischen den sortierten Werten.
v = sort(v(~isnan(v)));
n = numel(v);
if n == 0
    q = NaN;
    return
end
pos = 1 + p * (n - 1);
u = floor(pos);
o = min(u + 1, n);
q = v(u) + (pos - u) * (v(o) - v(u));
end
