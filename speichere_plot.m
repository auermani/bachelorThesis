function speichere_plot(fig, ordner, name, offenLassen)
%SPEICHERE_PLOT  Abbildung als PNG (200 dpi) und als MATLAB-FIG speichern.
%   offenLassen = false: das Fenster wird danach geschlossen.
%   Die FIG-Datei oeffnet sich spaeter immer sichtbar (openfig/Doppelklick),
%   auch wenn die Abbildung unsichtbar erzeugt wurde.
if nargin < 4
    offenLassen = true;
end
exportgraphics(fig, fullfile(ordner, [name '.png']), 'Resolution', 200);
set(fig, 'CreateFcn', 'set(gcbo, ''Visible'', ''on'')');
savefig(fig, fullfile(ordner, [name '.fig']));
set(fig, 'CreateFcn', '');
if ~offenLassen
    close(fig);
end
end
