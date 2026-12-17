function [T20, T30, xi20, xi30] = nachhallzeit_aus_edc(edc_dB, t, dynamik_dB, grenzen)
%NACHHALLZEIT_AUS_EDC  T20 und T30 aus einer EDC (OENORM EN ISO 3382-2:2009).
%   [T20, T30, xi20, xi30] = nachhallzeit_aus_edc(edc_dB, t, dynamik_dB, grenzen)
%
%   edc_dB     : EDC in dB (0 dB bei t = 0)
%   t          : Zeitachse in s
%   dynamik_dB : Abstand Spitze - Rauschen in dB; [] = nicht pruefen
%                (z. B. bei einer gemittelten EDC)
%   grenzen    : Mindest-Dynamik, z. B. grenzen.T20 = 35; grenzen.T30 = 45
%                (OENORM EN ISO 3382-2:2009, 5.3.2)
%
%   Durch die EDC wird zwischen -5 dB und -25 dB (T20) bzw. -5 dB und
%   -35 dB (T30) eine Regressionsgerade gelegt. Die Nachhallzeit ist die
%   Zeit, in der diese Gerade um 60 dB faellt. NaN, wenn die EDC den
%   Bereich nicht erreicht oder die Dynamik nicht reicht.
%
%   xi20/xi30: Nichtlinearitaet der Abklingkurve in Promille nach
%   ISO 3382-2, Anhang B: xi = 1000 * (1 - r^2), r = Korrelationskoeffizient
%   der Regression. Faustregel: < 5 sehr gerade, > 10 gekruemmte Kurve.

[T20, xi20] = regression(edc_dB, t, -5, -25, dynamik_dB, grenzen.T20);
[T30, xi30] = regression(edc_dB, t, -5, -35, dynamik_dB, grenzen.T30);
end

function [T, xi] = regression(edc_dB, t, oben, unten, dyn, dynMin)
T = NaN;
xi = NaN;
if ~isempty(dyn) && dyn < dynMin
    return
end
i1 = find(edc_dB <= oben,  1, 'first');
i2 = find(edc_dB <= unten, 1, 'first');
if isempty(i1) || isempty(i2) || i2 - i1 < 3
    return
end
p = polyfit(t(i1:i2), edc_dB(i1:i2), 1);   % p(1) = Steigung in dB/s
if p(1) < 0
    T = -60 / p(1);
    r = corrcoef(t(i1:i2), edc_dB(i1:i2));
    xi = 1000 * (1 - r(1, 2)^2);
end
end
