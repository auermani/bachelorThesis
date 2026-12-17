function [m, s, n] = ohne_nan(v)
%OHNE_NAN  Mittelwert, Standardabweichung und Anzahl ohne NaN-Werte.
v = v(~isnan(v));
n = numel(v);
m = mean(v);
s = std(v);
end
