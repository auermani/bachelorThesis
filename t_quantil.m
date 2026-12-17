function t = t_quantil(p, nu)
%T_QUANTIL  Quantil der Student-t-Verteilung (ohne Statistics Toolbox).
%   t = t_quantil(0.975, n-1) liefert den Faktor fuer ein zweiseitiges
%   95-%-Konfidenzintervall des Mittelwerts:  KI = t * s / sqrt(n).
%   Gleich wie tinv(p, nu), aber nur mit betaincinv aus Basis-MATLAB.

x = betaincinv(2 * (1 - p), nu / 2, 0.5);
t = sqrt(nu * (1 ./ x - 1));
end
