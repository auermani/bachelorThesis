function n0 = onset_finden(h)
%ONSET_FINDEN  Beginn der Impulsantwort nach ISO 3382-1, Anhang A.3.4.
%   n0 = onset_finden(h) liefert den Index des ersten Samples, bei dem
%   h^2 erstmals hoechstens 20 dB unter dem Maximum liegt. Ab diesem
%   Zeitpunkt wird die IR ausgewertet (t = 0 fuer EDC, EDT, C50, C80).

e = h(:).^2;
n0 = find(e >= max(e) * 10^(-20/10), 1, 'first');
end
