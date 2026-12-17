function [farbe, grenzen, namen] = farbe_xi(xi)
%FARBE_XI  Farbe fuer die Nichtlinearitaet xi (Promille), Klassen wie im
%   Vergleichsplot des Datenpakets: 0-5, 5-10, 10-30, 30-100, > 100.
%   Ohne Argument (oder xi = []) nur die Klassen zurueckgeben.

grenzen = [5 10 30 100];
namen = {'\xi < 5', '\xi 5-10', '\xi 10-30', '\xi 30-100', '\xi > 100'};
palette = [0.00 0.39 0.00;     % dunkelgruen
           0.56 0.93 0.56;     % hellgruen
           1.00 1.00 0.00;     % gelb
           1.00 0.65 0.00;     % orange
           1.00 0.00 0.00];    % rot
if nargin < 1 || isempty(xi)
    farbe = palette;
    return
end
farbe = repmat([0.6 0.6 0.6], numel(xi), 1);     % grau = kein Wert
for k = 1:numel(xi)
    if ~isnan(xi(k))
        farbe(k, :) = palette(sum(xi(k) >= grenzen) + 1, :);
    end
end
end
