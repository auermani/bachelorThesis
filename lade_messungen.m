function M = lade_messungen(datenOrdner, tauscheLS3)
%LADE_MESSUNGEN  Liest takes.csv und waehlt die Messungen fuer den Vergleich.
%   M = lade_messungen(datenOrdner, tauscheLS3)
%
%   datenOrdner : Ordner REITERKASERNE_2026-11-04_IRs_IEM_analyzer
%   tauscheLS3  : true  -> Setup 5 (Log: WH3) wird als LS3 verwendet und
%                          Setup 3 (Log: LS3) weggelassen. Laut Ankunftszeiten
%                          standen die beiden Quellen vertauscht (README).
%                 false -> Beschriftung wie im Log (Setup 3 = LS3).
%
%   Ausgewaehlt werden
%     ISO : NTi Ch1-Ch4 (M1-M4) mit Dodekaeder, Setups 1, 2 und 5 (bzw. 3)
%     APP : iPhone 16 Pro mit JBL Xtreme 4, Block APP (Setups 8-21)
%   jeweils die Hauptmessung (main_take) und die Wiederholungen in derselben
%   Sitzung. Nicht verwendet: die Nachmittags-Wiederholungen 14:31-14:34
%   (nicht im Log, andere Verstaerkung) und die fruehere Messung von Setup 3
%   (Quelle wurde dazwischen verschoben).
%
%   M ist ein Struct-Array mit einem Eintrag pro IR:
%     datei, system ('ISO'/'APP'), setup, quelle, empfaenger, paar,
%     haupt (true = Hauptmessung), gruppe, T20_ana, T30_ana, T20_app, T30_app
%   T20_ana/T30_ana sind die Werte des IEM-Analyzers aus takes.csv
%   (Oktaven 125 Hz - 4 kHz), nur zur Kontrolle.
%   T20_app/T30_app sind die Werte, die die BMR-App selbst ausgegeben hat
%   (Spalten app_T20_..., app_T30_...; nur bei iPhone-Messungen, sonst NaN).

if nargin < 2
    tauscheLS3 = true;
end

T = readtable(fullfile(datenOrdner, 'takes.csv'), 'Delimiter', ',');

txt = @(name) cellstr(string(T.(name)));
setup    = zahl(T.setup);
kanal    = zahl(T.channel);
block    = txt('block');
quelle   = txt('source');
empf     = txt('receiver');
geraet   = txt('device');
rolle    = txt('take_role');
datei    = txt('ir_file');
gruppe   = txt('group');
haupt    = wahr(T.main_take);

baender = {'125','250','500','1k','2k','4k'};
T20 = zeros(height(T), numel(baender));
T30 = T20; T20app = T20; T30app = T20;
for b = 1:numel(baender)
    T20(:, b) = zahl(T.(['T20_' baender{b}]));
    T30(:, b) = zahl(T.(['T30_' baender{b}]));
    T20app(:, b) = zahl(T.(['app_T20_' baender{b}]));
    T30app(:, b) = zahl(T.(['app_T30_' baender{b}]));
end

% --- Auswahl ------------------------------------------------------------
gleicheSitzung = haupt | strncmp(rolle, 'repeat in the same session', 26);

if tauscheLS3
    isoSetups = [1 2 5];
else
    isoSetups = [1 2 3];
end
istISO = strcmp(geraet, 'NTi') & ismember(kanal, 1:4) & ...
         ismember(setup, isoSetups) & gleicheSitzung;
istAPP = strcmp(geraet, 'iPhone') & strcmp(block, 'APP');

% Quellen-Beschriftung korrigieren (Setup 5 stand auf LS3)
if tauscheLS3
    quelle(setup == 5) = {'LS3'};
end

idx = find(istISO | istAPP);
M = struct([]);
for k = 1:numel(idx)
    i = idx(k);
    M(k).datei      = fullfile(datenOrdner, datei{i});
    if istISO(i), M(k).system = 'ISO'; else, M(k).system = 'APP'; end
    M(k).setup      = setup(i);
    M(k).quelle     = quelle{i};
    M(k).empfaenger = empf{i};
    M(k).paar       = [quelle{i} '-' empf{i}];
    M(k).haupt      = haupt(i);
    M(k).gruppe     = gruppe{i};
    M(k).T20_ana    = T20(i, :);
    M(k).T30_ana    = T30(i, :);
    M(k).T20_app    = T20app(i, :);
    M(k).T30_app    = T30app(i, :);
end

fprintf('%d IRs geladen: ISO %d (davon %d Hauptmessungen), APP %d (davon %d)\n', ...
    numel(M), sum(strcmp({M.system}, 'ISO')), ...
    sum(strcmp({M.system}, 'ISO') & [M.haupt]), ...
    sum(strcmp({M.system}, 'APP')), ...
    sum(strcmp({M.system}, 'APP') & [M.haupt]));
end

% ------------------------------------------------------------------------
function v = zahl(spalte)
% Spalte als double, egal ob readtable sie als Zahl oder Text gelesen hat
if isnumeric(spalte) || islogical(spalte)
    v = double(spalte);
else
    v = str2double(string(spalte));
end
end

function v = wahr(spalte)
% "True"/"False" (Text) oder logisch -> logical
if islogical(spalte)
    v = spalte;
elseif isnumeric(spalte)
    v = spalte ~= 0;
else
    v = strcmpi(string(spalte), 'true');
end
end
