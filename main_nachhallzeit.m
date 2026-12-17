%% Nachhallzeit: iPhone + JBL gegen NTi + Dodekaeder (Reiterkaserne, 04.11.2026)
%
% Nur die Nachhallzeit (T20, T30). Vergleich auf denselben 12
% Quelle-Empfaenger-Paaren (LS1-LS3 x M1-M4):
%   ISO : NTi-Messmikrofone M1-M4 mit Dodekaeder (Referenz, ISO 3382-2)
%   APP : iPhone 16 Pro mit BMR-App und JBL Xtreme 4
%
% Ablauf
%   1  Messungen laden
%   2  Pro IR und Oktave: Energy Decay Curve (EDC) und T20/T30
%   3  Kontrolle gegen die T30-Werte des IEM-Analyzers
%   4  EDCs pro System mitteln und vergleichen        -> Abb. 1 und 2
%      (zusaetzlich jedes Band einzeln in ergebnisse/einzeln)
%   5  12 EDCs mitteln, eine Regression, Bootstrap   -> Abb. 9
%   6  T20/T30 der Einzelmessungen: Statistik          -> Abb. 3 und 4
%   7  Streuung der Wiederholungen
%   8  Tabellen speichern
%   9  Vergleich pro Positionspaar (LS1-M1, LS1-M2, ...)  -> Abb. 5, 6 und
%      je eine Abbildung pro Paar im Unterordner ergebnisse/paare
%  10  Werte der App-Ausgabe gegen die Referenz             -> Abb. 7
%  11  Dasselbe wie Abb. 3/4 mit den Werten des IEM-Analyzers -> Abb. 8
%
% Abschnitt 5 rechnet ausserdem den Vorschlag des Betreuers: die 12 EDCs
% eines Systems mitteln und nur eine Regressionsgerade legen (Abb. 9).
%
% Welche Abbildungen erstellt werden, steht in Abschnitt 0 unter cfg.plot.
% Mit cfg.zeigeFenster = false werden sie nur gespeichert, ohne Fenster.
%
% Benoetigt MATLAB R2020a oder neuer und die Signal Processing Toolbox.
% Ausfuehren mit dem Ordner dieser Datei als aktuellem Ordner.
% Ergebnisse (CSV, PNG, FIG) landen im Unterordner "ergebnisse".

clear; close all; clc;

%% 0  Einstellungen ------------------------------------------------------

cfg.datenOrdner = fullfile('..', 'REITERKASERNE_2026-11-04_IRs_IEM_analyzer');
cfg.ergebnisOrdner = 'ergebnisse';

% Setup 3 und 5 standen laut Ankunftszeiten vertauscht (README der Daten).
% true: Setup 5 wird als LS3 verwendet, Setup 3 weggelassen.
cfg.tauscheLS3 = true;

% Oktaven 125 Hz - 4 kHz (ISO 3382-2), 0 = breitbandig (125 Hz - 4 kHz)
cfg.fc = [125 250 500 1000 2000 4000 0];
cfg.bandName = {'125 Hz', '250 Hz', '500 Hz', '1 kHz', '2 kHz', '4 kHz', ...
                'breitbandig'};

% Jede IR wird nach tEnde abgeschnitten. In den App-IRs kommt ab ca. 2,25 s
% der Jingle nach dem Sweep; bei T ~ 1,1 s ist das Rauschen nach ca. 1,4 s
% erreicht. Gleiches Fenster fuer beide Systeme.
cfg.tEnde = 2.0;

% Mindest-Dynamik Spitze - Rauschen (OENORM EN ISO 3382-2:2009, 5.3.2)
cfg.grenzen.T20 = 35;     % dB
cfg.grenzen.T30 = 45;     % dB

% Just Noticeable Difference der Nachhallzeit: 5 % (ISO 3382-1, Tab. A.1)
cfg.jnd = 0.05;

% Bootstrap fuer die gemittelte EDC (Abschnitt 5): Anzahl Wiederholungen
cfg.nBoot = 1000;

% Abbildungen ein- (true) und ausschalten (false). Die Tabellen (CSV)
% werden immer geschrieben.
cfg.zeigeFenster  = false;  % false: nur speichern, keine Fenster oeffnen
cfg.plot.abb1     = true;   % EDCs aller Messungen + Mittel
cfg.plot.abb2     = true;   % Differenz der gemittelten EDCs
cfg.plot.einzeln  = true;   % Abb. 1 und 2 pro Band einzeln (14 Bilder)
cfg.plot.abb3     = true;   % T20/T30 ueber der Frequenz
cfg.plot.abb4     = true;   % gepaarte Abweichung pro Band
cfg.plot.abb5und6 = true;   % T20/T30 pro Positionspaar (Uebersicht)
cfg.plot.paare    = true;   % je eine Abbildung pro Paar (12 Bilder)
cfg.plot.abb7     = true;   % Ausgabe der App
cfg.plot.abb8     = true;   % Werte des IEM-Analyzers
cfg.plot.abb9     = true;   % eine Regression durch die gemittelte EDC

cfg.farbeISO = [0 0 0];
cfg.farbeAPP = [0.85 0.33 0.10];
cfg.hellISO  = [0.75 0.75 0.75];
cfg.hellAPP  = 1 - 0.35 * (1 - cfg.farbeAPP);

if ~exist(cfg.ergebnisOrdner, 'dir')
    mkdir(cfg.ergebnisOrdner);
end
if cfg.zeigeFenster
    set(0, 'DefaultFigureVisible', 'on');
else
    set(0, 'DefaultFigureVisible', 'off');
end

%% 1  Messungen laden ----------------------------------------------------

M = lade_messungen(cfg.datenOrdner, cfg.tauscheLS3);
nIR = numel(M);
nB = numel(cfg.fc);
nOkt = nB - 1;                         % Oktaven ohne "breitbandig"

istISO = strcmp({M.system}, 'ISO').';
istAPP = strcmp({M.system}, 'APP').';
istHaupt = [M.haupt].';
hISO = find(istISO & istHaupt);        % 12 Hauptmessungen Referenz
hAPP = find(istAPP & istHaupt);        % 12 Hauptmessungen App

%% 2  EDC und T20/T30 pro IR und Band ------------------------------------
% Schritte pro IR:
%  a) IR laden, nach tEnde abschneiden
%  b) Onset (Beginn der IR) nach ISO 3382-1 A.3.4 aus der breitbandigen IR
%  c) pro Band: Oktavfilter, ab dem Onset auswerten
%  d) Lundeby: Schnittpunkt mit dem Rauschen, Restenergie kompensieren
%  e) Schroeder-Rueckwaertsintegration -> EDC
%  f) Regression -5..-25 dB (T20) bzw. -5..-35 dB (T30)

EDC = cell(nIR, nB);                   % EDC linear, auf 1 normiert
T20 = nan(nIR, nB);
T30 = nan(nIR, nB);
xi20 = nan(nIR, nB);                   % Nichtlinearitaet in Promille
xi30 = nan(nIR, nB);
dynamik = nan(nIR, nB);
schnitt = nan(nIR, nB);

for i = 1:nIR
    [x, fs] = audioread(M(i).datei);
    x = x(1:min(end, round(cfg.tEnde * fs)), 1);
    n0 = onset_finden(x);

    for b = 1:nB
        y = oktavband_filter(x, fs, cfg.fc(b));
        y = y(n0:end);
        [edc_dB, t, info] = schroeder_edc(y, fs);
        [T20(i, b), T30(i, b), xi20(i, b), xi30(i, b)] = ...
            nachhallzeit_aus_edc(edc_dB, t, info.dynamik_dB, cfg.grenzen);
        EDC{i, b} = 10.^(edc_dB / 10);
        dynamik(i, b) = info.dynamik_dB;
        schnitt(i, b) = info.tc;
    end
end

%% 3  Kontrolle gegen den IEM-Analyzer -----------------------------------

T30ana = vertcat(M.T30_ana);           % Oktaven 125 Hz - 4 kHz
abw = 100 * (T30(:, 1:nOkt) - T30ana) ./ T30ana;
abw = abw(istHaupt, :);
abw = abw(~isnan(abw));
fprintf('\nKontrolle T30 gegen IEM-Analyzer (%d Werte): ', numel(abw));
fprintf('Mittel %+.1f %%, Median %+.1f %%, max. |Abw.| %.1f %%\n', ...
        mean(abw), median(abw), max(abs(abw)));

%% 4  Gemittelte EDCs ----------------------------------------------------

mISO = cell(1, nB);
mAPP = cell(1, nB);
for b = 1:nB
    mISO{b} = mittle_edc(EDC(hISO, b), fs);
    mAPP{b} = mittle_edc(EDC(hAPP, b), fs);
end

if cfg.plot.abb1
    % Abb. 1: alle EDCs (duenn) und Mittelwert +-1 sigma (dick, Flaeche)
    fig1 = figure('Name', 'EDC-Vergleich', 'Position', [50 50 1400 750]);
    for b = 1:nB
        subplot(2, 4, b); hold on; grid on; box on;
        for i = hISO.'
            plot((0:numel(EDC{i, b})-1) / fs, 10*log10(EDC{i, b}), 'Color', cfg.hellISO);
        end
        for i = hAPP.'
            plot((0:numel(EDC{i, b})-1) / fs, 10*log10(EDC{i, b}), 'Color', cfg.hellAPP);
        end
        hI = zeichne_mittel(mISO{b}, cfg.farbeISO);
        hA = zeichne_mittel(mAPP{b}, cfg.farbeAPP);
        xlim([0 1.5]); ylim([-70 0]);
        title(cfg.bandName{b});
        xlabel('t in s'); ylabel('EDC in dB');
    end
    legend([hI hA], {'NTi + Dodekaeder', 'iPhone + JBL'}, 'Location', 'southwest');
    sgtitle('Energy Decay Curves: 12 Paare je System, Mittelwert \pm 1\sigma');
    speichere_plot(fig1, cfg.ergebnisOrdner, '1_edc_vergleich', cfg.zeigeFenster);
end

if cfg.plot.abb2
    % Abb. 2: Differenz der gemittelten EDCs (App - ISO) gegen die Streuung der
    % Referenz. Im grauen Band: App weicht im Mittel nicht staerker ab als die
    % ISO-Positionen untereinander streuen.
    fig2 = figure('Name', 'EDC-Differenz', 'Position', [80 80 1400 750]);
    for b = 1:nB
        subplot(2, 4, b); hold on; grid on; box on;
        n = min(numel(mISO{b}.dB), numel(mAPP{b}.dB));
        t = (0:n-1).' / fs;
        s = mISO{b}.std_dB(1:n);
        hS = fill([t; flipud(t)], [s; -flipud(s)], [0.85 0.85 0.85], 'EdgeColor', 'none');
        plot([0 1.5], [0 0], 'k');
        hD = plot(t, mAPP{b}.dB(1:n) - mISO{b}.dB(1:n), 'Color', cfg.farbeAPP, 'LineWidth', 1.5);
        xlim([0 1.5]); ylim([-8 8]);
        title(cfg.bandName{b});
        xlabel('t in s'); ylabel('\DeltaEDC in dB');
    end
    legend([hS hD], {'\pm 1\sigma Referenz', 'iPhone minus NTi (Mittel)'}, ...
           'Location', 'southwest');
    sgtitle('Differenz der gemittelten EDCs');
    speichere_plot(fig2, cfg.ergebnisOrdner, '2_edc_differenz', cfg.zeigeFenster);
end

if cfg.plot.einzeln
    % Abb. 1 und 2 zusaetzlich pro Band als einzelne, grosse Abbildung
    % (Unterordner ergebnisse/einzeln), z. B. um Details zu zeigen
    einzelOrdner = fullfile(cfg.ergebnisOrdner, 'einzeln');
    if ~exist(einzelOrdner, 'dir')
        mkdir(einzelOrdner);
    end
    dateiName = strrep(strrep(cfg.bandName, ' ', ''), '-', '_');   % z. B. '1kHz'
    for b = 1:nB
        % EDCs dieses Bands
        fig = figure('Name', ['EDC ' cfg.bandName{b}], 'Position', [100 100 1000 700]);
        hold on; grid on; box on;
        for i = hISO.'
            plot((0:numel(EDC{i, b})-1) / fs, 10*log10(EDC{i, b}), 'Color', cfg.hellISO);
        end
        for i = hAPP.'
            plot((0:numel(EDC{i, b})-1) / fs, 10*log10(EDC{i, b}), 'Color', cfg.hellAPP);
        end
        hI = zeichne_mittel(mISO{b}, cfg.farbeISO);
        hA = zeichne_mittel(mAPP{b}, cfg.farbeAPP);
        xlim([0 1.5]); ylim([-70 0]);
        xlabel('t in s'); ylabel('EDC in dB');
        title(['Energy Decay Curves, ' cfg.bandName{b} ': 12 Paare je System, Mittel \pm 1\sigma']);
        legend([hI hA], {'NTi + Dodekaeder', 'iPhone + JBL'}, 'Location', 'northeast');
        set(gca, 'FontSize', 13);
        speichere_plot(fig, einzelOrdner, ['1_edc_' dateiName{b}], false);

        % Differenz dieses Bands
        fig = figure('Name', ['EDC-Differenz ' cfg.bandName{b}], 'Position', [100 100 1000 700]);
        hold on; grid on; box on;
        n = min(numel(mISO{b}.dB), numel(mAPP{b}.dB));
        t = (0:n-1).' / fs;
        s = mISO{b}.std_dB(1:n);
        hS = fill([t; flipud(t)], [s; -flipud(s)], [0.85 0.85 0.85], 'EdgeColor', 'none');
        plot([0 1.5], [0 0], 'k');
        hD = plot(t, mAPP{b}.dB(1:n) - mISO{b}.dB(1:n), 'Color', cfg.farbeAPP, 'LineWidth', 2);
        xlim([0 1.5]); ylim([-8 8]);
        xlabel('t in s'); ylabel('\DeltaEDC in dB');
        title(['Differenz der gemittelten EDCs, ' cfg.bandName{b}]);
        legend([hS hD], {'\pm 1\sigma Referenz', 'iPhone minus NTi (Mittel)'}, 'Location', 'southwest');
        set(gca, 'FontSize', 13);
        speichere_plot(fig, einzelOrdner, ['2_edc_differenz_' dateiName{b}], false);
    end
end

%% 5  Eine Regression durch die gemittelte EDC (Vorschlag Betreuer) -----
% Pro System und Band werden die 12 EDCs (je Positionspaar die
% Hauptmessung) linear gemittelt (mittle_edc, wie in Abb. 1) und dann nur
% EINE Regressionsgerade durch diese gemittelte EDC gelegt
% (-5..-25 dB fuer T20, -5..-35 dB fuer T30).
% Die Dynamik wird hier nicht mehr geprueft ([]): jede einzelne EDC wurde
% schon am Rauschen abgeschnitten und kompensiert.
%
% Weil es pro System nur einen Wert gibt, laesst sich daraus direkt keine
% Unsicherheit angeben. Deshalb ein Bootstrap ueber die Paare: cfg.nBoot-mal
% werden 12 Paare mit Zuruecklegen gezogen (fuer beide Systeme dieselben),
% beide Mittel-EDCs neu gebildet und die Regression wiederholt. Das
% 2,5-%- und 97,5-%-Quantil ergeben das 95-%-Intervall.
% Zum Vergleich: Mittel der Einzelwerte (gepaart) mit t-Konfidenzintervall
% wie in Abb. 4.

groesse = {'T20', 'T30'};
[~, ia, ii] = intersect({M(hAPP).paar}, {M(hISO).paar}, 'stable');
pAPP = hAPP(ia);                       % gleiche Reihenfolge der Paare
pISO = hISO(ii);
nP = numel(pAPP);

mT = struct('ISO20', nan(1, nB), 'ISO30', nan(1, nB), ...
            'APP20', nan(1, nB), 'APP30', nan(1, nB));
for b = 1:nB
    mi = mittle_edc(EDC(pISO, b), fs);
    ma = mittle_edc(EDC(pAPP, b), fs);
    [mT.ISO20(b), mT.ISO30(b)] = nachhallzeit_aus_edc(mi.dB, mi.t, [], cfg.grenzen);
    [mT.APP20(b), mT.APP30(b)] = nachhallzeit_aus_edc(ma.dB, ma.t, [], cfg.grenzen);
end

% Bootstrap
rng(1);                                % reproduzierbar
bI20 = nan(cfg.nBoot, nB); bI30 = bI20; bA20 = bI20; bA30 = bI20;
for r = 1:cfg.nBoot
    k = randi(nP, nP, 1);
    for b = 1:nB
        mi = mittle_edc(EDC(pISO(k), b), fs);
        ma = mittle_edc(EDC(pAPP(k), b), fs);
        [bI20(r, b), bI30(r, b)] = nachhallzeit_aus_edc(mi.dB, mi.t, [], cfg.grenzen);
        [bA20(r, b), bA30(r, b)] = nachhallzeit_aus_edc(ma.dB, ma.t, [], cfg.grenzen);
    end
end
quant = @(v, p) quantil_ohne_nan(v, p);

mittelWert = {[mT.ISO20; mT.APP20], [mT.ISO30; mT.APP30]};
bootI = {bI20, bI30};
bootA = {bA20, bA30};
werteEinzel = {T20, T30};
zeilen = {};
E = struct();                          % fuer Abb. 9
for g = 1:2
    for b = 1:nB
        tI = mittelWert{g}(1, b);
        tA = mittelWert{g}(2, b);
        bd = 100 * (bootA{g}(:, b) - bootI{g}(:, b)) ./ bootI{g}(:, b);
        ciI = [quant(bootI{g}(:, b), 0.025), quant(bootI{g}(:, b), 0.975)];
        ciA = [quant(bootA{g}(:, b), 0.025), quant(bootA{g}(:, b), 0.975)];
        ciD = [quant(bd, 0.025), quant(bd, 0.975)];
        % Vergleich: Einzelwerte, gepaart, t-KI (wie Abb. 4)
        W = werteEinzel{g};
        dp = 100 * (W(pAPP, b) - W(pISO, b)) ./ W(pISO, b);
        [mDp, sDp, nDp] = ohne_nan(dp);
        kDp = t_quantil(0.975, nDp - 1) * sDp / sqrt(nDp);

        E.tI(g, b) = tI; E.tA(g, b) = tA; E.d(g, b) = 100 * (tA - tI) / tI;
        E.ciI(g, b, :) = ciI; E.ciA(g, b, :) = ciA; E.ciD(g, b, :) = ciD;
        E.dEinzel(g, b) = mDp; E.kEinzel(g, b) = kDp;

        zeilen(end+1, :) = {cfg.bandName{b}, groesse{g}, ...
            tI, ciI(1), ciI(2), tA, ciA(1), ciA(2), ...
            E.d(g, b), ciD(1), ciD(2), ciD(2) - ciD(1), ...
            mDp, 2 * kDp}; %#ok<SAGROW>
    end
end
tabMittel = cell2table(zeilen, 'VariableNames', {'Band', 'Groesse', ...
    'NTi_s', 'NTi_KI95_unten_s', 'NTi_KI95_oben_s', ...
    'iPhone_s', 'iPhone_KI95_unten_s', 'iPhone_KI95_oben_s', ...
    'Diff_Prozent', 'Diff_KI95_unten_Prozent', 'Diff_KI95_oben_Prozent', ...
    'Diff_KI95_Breite_Prozent', ...
    'Einzelwerte_Diff_Prozent', 'Einzelwerte_KI95_Breite_Prozent'});
disp(tabMittel);
writetable(tabMittel, fullfile(cfg.ergebnisOrdner, 'nachhallzeit_mittel_edc.csv'));

% Abb. 9: oben T aus der gemittelten EDC mit Bootstrap-Intervall, unten die
% Abweichung iPhone - NTi: eine Regression durch die gemittelte EDC
% (Bootstrap-KI) gegen Mittel der Einzelwerte (t-KI, wie Abb. 4)
if cfg.plot.abb9
    fig9 = figure('Name', 'Gemittelte EDC, eine Regression', 'Position', [140 140 1300 850]);
    x = 1:nOkt;
    for g = 1:2
        subplot(2, 2, g); hold on; grid on; box on;
        h1 = errorbar(x - 0.08, E.tI(g, 1:nOkt), E.tI(g, 1:nOkt) - E.ciI(g, 1:nOkt, 1), ...
                      E.ciI(g, 1:nOkt, 2) - E.tI(g, 1:nOkt), 'o-');
        set(h1, 'Color', cfg.farbeISO, 'MarkerFaceColor', cfg.farbeISO, 'LineWidth', 1.2);
        h2 = errorbar(x + 0.08, E.tA(g, 1:nOkt), E.tA(g, 1:nOkt) - E.ciA(g, 1:nOkt, 1), ...
                      E.ciA(g, 1:nOkt, 2) - E.tA(g, 1:nOkt), 's-');
        set(h2, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([0.6 1.4]);
        ylabel([groesse{g} ' in s']);
        title([groesse{g} ' aus der gemittelten EDC (12 Paare)']);
        if g == 2
            legend([h1 h2], {'NTi + Dodekaeder (\pm 95-%-Bootstrap)', ...
                'iPhone + JBL (\pm 95-%-Bootstrap)'}, 'Location', 'southeast');
        end

        subplot(2, 2, 2 + g); hold on; grid on; box on;
        xb = 1:nB;
        hJ = fill([0.5 nB+0.5 nB+0.5 0.5], 100 * cfg.jnd * [-1 -1 1 1], ...
                  [0.85 0.92 0.85], 'EdgeColor', 'none');
        plot([0.5 nB + 0.5], [0 0], 'k');
        h3 = errorbar(xb - 0.1, E.d(g, :), E.d(g, :) - E.ciD(g, :, 1), ...
                      E.ciD(g, :, 2) - E.d(g, :), 's');
        set(h3, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.5);
        h4 = errorbar(xb + 0.1, E.dEinzel(g, :), E.kEinzel(g, :), 'o');
        set(h4, 'Color', cfg.farbeISO, 'LineWidth', 1.2);
        set(gca, 'XTick', xb, 'XTickLabel', cfg.bandName);
        xlim([0.5 nB + 0.5]); ylim([-20 20]);
        xlabel('Band'); ylabel(['\Delta' groesse{g} ' in %']);
        title([groesse{g} ': iPhone minus NTi']);
        if g == 2
            legend([hJ h3 h4], {'JND \pm 5 %', ...
                'eine Regression durch gemittelte EDC (Bootstrap-KI)', ...
                'Mittel der Einzelwerte (t-KI, wie Abb. 4)'}, 'Location', 'southwest');
        end
    end
    sgtitle('Vorschlag Betreuer: 12 EDCs mitteln, eine Regressionsgerade');
    speichere_plot(fig9, cfg.ergebnisOrdner, '9_mittlere_edc_regression', cfg.zeigeFenster);
end

%% 6  Statistik der Einzelmessungen --------------------------------------
% Pro Band, fuer T20 und T30:
%   ISO: Mittelwert, Standardabweichung, 95-%-KI des Mittelwerts
%   APP: Mittelwert, Standardabweichung
%   Differenz der Mittelwerte in %, in KI-Halbbreiten und in JND
%   gepaarte Differenz (App - ISO auf demselben Paar) in %, mit 95-%-KI
%   Anzahl App-Werte innerhalb der Spannweite der Referenz

% pAPP/pISO (gleiche Paare, gleiche Reihenfolge) kommen aus Abschnitt 5
fprintf('%d Paare mit ISO- und App-Messung.\n', numel(pAPP));

groesse = {'T20', 'T30'};
werte = {T20, T30};
zeilen = {};
for b = 1:nB
    for g = 1:2
        W = werte{g};
        [mI, sI, nI] = ohne_nan(W(hISO, b));
        [mA, sA, nA] = ohne_nan(W(hAPP, b));
        ki = t_quantil(0.975, nI - 1) * sI / sqrt(nI);
        d = mA - mI;

        dp = 100 * (W(pAPP, b) - W(pISO, b)) ./ W(pISO, b);
        [mDp, sDp, nDp] = ohne_nan(dp);
        kiDp = t_quantil(0.975, nDp - 1) * sDp / sqrt(nDp);

        vI = W(hISO, b); vA = W(hAPP, b);
        imBereich = sum(vA >= min(vI) & vA <= max(vI));

        if g == 1, ausMittel = [mT.ISO20(b) mT.APP20(b)];
        else,      ausMittel = [mT.ISO30(b) mT.APP30(b)]; end

        zeilen(end+1, :) = {cfg.bandName{b}, groesse{g}, ...
            nI, mI, sI, ki, nA, mA, sA, ...
            100 * d / mI, d / ki, (d / mI) / cfg.jnd, ...
            nDp, mDp, kiDp, imBereich, ...
            ausMittel(1), ausMittel(2), ...
            100 * (ausMittel(2) - ausMittel(1)) / ausMittel(1)}; %#ok<SAGROW>
    end
end
tabStat = cell2table(zeilen, 'VariableNames', {'Band', 'Groesse', ...
    'n_ISO', 'ISO_mittel_s', 'ISO_std_s', 'ISO_KI95_s', ...
    'n_APP', 'APP_mittel_s', 'APP_std_s', ...
    'Diff_Prozent', 'Diff_in_KI', 'Diff_in_JND', ...
    'n_Paare', 'gepaart_Diff_Prozent', 'gepaart_KI95_Prozent', ...
    'APP_in_ISO_Spannweite', ...
    'ISO_aus_MittelEDC_s', 'APP_aus_MittelEDC_s', 'MittelEDC_Diff_Prozent'});
disp(tabStat);

if cfg.plot.abb3
    % Abb. 3: T20 und T30 ueber der Frequenz
    fig3 = figure('Name', 'Nachhallzeit', 'Position', [110 110 1300 500]);
    x = 1:nOkt;
    for g = 1:2
        W = werte{g};
        subplot(1, 2, g); hold on; grid on; box on;
        mI = nan(1, nOkt); ki = mI; lo = mI; hi = mI; mA = mI;
        for b = 1:nOkt
            [mI(b), sI, nI] = ohne_nan(W(hISO, b));
            ki(b) = t_quantil(0.975, nI - 1) * sI / sqrt(nI);
            lo(b) = min(W(hISO, b)); hi(b) = max(W(hISO, b));
            mA(b) = ohne_nan(W(hAPP, b));
        end
        hR = fill([x fliplr(x)], [lo fliplr(hi)], [0.88 0.88 0.88], 'EdgeColor', 'none');
        hI = errorbar(x - 0.1, mI, ki, 'o-');
        set(hI, 'Color', cfg.farbeISO, 'MarkerFaceColor', cfg.farbeISO, 'LineWidth', 1.2);
        hE = plot(x + 0.1, W(hAPP, 1:nOkt), '.');
        set(hE, 'Color', cfg.hellAPP, 'MarkerSize', 10);
        hA = plot(x + 0.1, mA, 's-');
        set(hA, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
        if g == 1, mm = [mT.ISO20; mT.APP20]; else, mm = [mT.ISO30; mT.APP30]; end
        hMI = plot(x - 0.1, mm(1, 1:nOkt), 'kx', 'MarkerSize', 9, 'LineWidth', 1.2);
        hMA = plot(x + 0.1, mm(2, 1:nOkt), 'x', 'MarkerSize', 9, 'LineWidth', 1.2);
        set(hMA, 'Color', cfg.farbeAPP);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([0.6 1.5]);
        xlabel('Oktavband'); ylabel([groesse{g} ' in s']);
        title(groesse{g});
    end
    legend([hR hI hE(1) hA hMI hMA], {'Spannweite NTi (12 Paare)', ...
        'Mittel NTi \pm 95-%-KI', 'iPhone einzeln', 'Mittel iPhone', ...
        'NTi aus gemittelter EDC', 'iPhone aus gemittelter EDC'}, ...
        'Location', 'southeast');
    speichere_plot(fig3, cfg.ergebnisOrdner, '3_nachhallzeit_frequenz', cfg.zeigeFenster);
end

if cfg.plot.abb4
    % Abb. 4: gepaarte Abweichung iPhone - NTi in %, pro Paar und Band,
    % mit Mittel +- 95-%-KI und der JND (+-5 %)
    fig4 = figure('Name', 'Abweichung pro Paar', 'Position', [140 140 1300 500]);
    x = 1:nB;
    for g = 1:2
        W = werte{g};
        subplot(1, 2, g); hold on; grid on; box on;
        hJ = fill([0.5 nB+0.5 nB+0.5 0.5], 100 * cfg.jnd * [-1 -1 1 1], ...
                  [0.85 0.92 0.85], 'EdgeColor', 'none');
        plot([0.5 nB+0.5], [0 0], 'k');
        mD = nan(1, nB); kD = mD;
        for b = 1:nB
            dp = 100 * (W(pAPP, b) - W(pISO, b)) ./ W(pISO, b);
            hP = plot(b + 0.15 * (rand(size(dp)) - 0.5), dp, '.');
            set(hP, 'Color', cfg.hellAPP, 'MarkerSize', 12);
            [mD(b), sD, nD] = ohne_nan(dp);
            kD(b) = t_quantil(0.975, nD - 1) * sD / sqrt(nD);
        end
        hM = errorbar(x, mD, kD, 's');
        set(hM, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.5);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName);
        xlim([0.5 nB + 0.5]); ylim([-20 20]);
        xlabel('Band'); ylabel(['\Delta' groesse{g} ' in %']);
        title([groesse{g} ': iPhone minus NTi, gleiche Position']);
    end
    legend([hJ hP hM], {'JND \pm 5 %', 'einzelnes Paar', 'Mittel \pm 95-%-KI'}, ...
           'Location', 'southwest');
    speichere_plot(fig4, cfg.ergebnisOrdner, '4_abweichung_pro_paar', cfg.zeigeFenster);
end

%% 7  Wiederholungen -----------------------------------------------------
% Standardabweichung der Wiederholungen an derselben Position (gleiche
% Gruppe in takes.csv), gemittelt ueber die Gruppen. Zeigt, wie stark ein
% System bei unveraenderter Position von Messung zu Messung schwankt.

zeilen = {};
for sys = {'ISO', 'APP'}
    sel = find(strcmp({M.system}, sys{1}));
    gruppen = unique({M(sel).gruppe});
    for b = 1:nB
        for g = 1:2
            W = werte{g};
            s = [];
            for k = 1:numel(gruppen)
                ig = sel(strcmp({M(sel).gruppe}, gruppen{k}));
                [mg, sg, ng] = ohne_nan(W(ig, b));
                if ng >= 2
                    s(end+1) = 100 * sg / mg; %#ok<SAGROW>
                end
            end
            if isempty(s), s = NaN; end
            zeilen(end+1, :) = {sys{1}, cfg.bandName{b}, groesse{g}, ...
                sum(~isnan(s)), mean(s), max(s)}; %#ok<SAGROW>
        end
    end
end
tabWdh = cell2table(zeilen, 'VariableNames', {'System', 'Band', 'Groesse', ...
    'n_Gruppen', 'Std_mittel_Prozent', 'Std_max_Prozent'});
disp(tabWdh);

%% 8  Tabellen speichern -------------------------------------------------

writetable(tabStat, fullfile(cfg.ergebnisOrdner, 'statistik_nachhallzeit.csv'));
writetable(tabWdh, fullfile(cfg.ergebnisOrdner, 'wiederholungen.csv'));

zeilen = {};
for i = 1:nIR
    for b = 1:nB
        zeilen(end+1, :) = {M(i).system, M(i).setup, M(i).paar, M(i).haupt, ...
            cfg.bandName{b}, T20(i, b), T30(i, b), dynamik(i, b), ...
            schnitt(i, b), M(i).datei}; %#ok<SAGROW>
    end
end
tabEinzel = cell2table(zeilen, 'VariableNames', {'System', 'Setup', 'Paar', ...
    'Hauptmessung', 'Band', 'T20_s', 'T30_s', 'Dynamik_dB', ...
    'Schnittpunkt_s', 'Datei'});
writetable(tabEinzel, fullfile(cfg.ergebnisOrdner, 'nachhallzeit_einzeln.csv'));

%% 9  Vergleich pro Positionspaar ----------------------------------------
% Wie der Vergleich im Datenpaket (plots/compare_LS1-M1.png usw.): fuer
% jedes Paar die Hauptmessung NTi + Dodekaeder gegen iPhone + JBL, T20 und
% T30 ueber der Frequenz. Zusaetzlich hier: LS3 (aus Setup 5), T30 und die
% Abweichung in %. Die Marker der Einzelabbildungen sind nach der
% Nichtlinearitaet xi eingefaerbt (ISO 3382-2, Anhang B).

paarOrdner = fullfile(cfg.ergebnisOrdner, 'paare');
if ~exist(paarOrdner, 'dir')
    mkdir(paarOrdner);
end
quellen = {'LS1', 'LS2', 'LS3'};
mikros = {'M1', 'M2', 'M3', 'M4'};
xiWerte = {xi20, xi30};
x = 1:nOkt;

if cfg.plot.abb5und6
    % Abb. 5 (T20) und Abb. 6 (T30): Uebersicht, Zeilen = Quelle, Spalten = Mikrofon
    for g = 1:2
        W = werte{g};
        fig = figure('Name', [groesse{g} ' pro Paar'], 'Position', [60 60 1500 850]);
        for q = 1:numel(quellen)
            for m = 1:numel(mikros)
                paar = [quellen{q} '-' mikros{m}];
                iI = hISO(strcmp({M(hISO).paar}, paar));
                iA = hAPP(strcmp({M(hAPP).paar}, paar));
                subplot(numel(quellen), numel(mikros), (q-1)*numel(mikros) + m);
                hold on; grid on; box on;
                if isempty(iI) || isempty(iA)
                    title([paar ': keine Daten']);
                    continue
                end
                hI = plot(x, W(iI, 1:nOkt), 'o-', 'Color', cfg.farbeISO, ...
                          'MarkerFaceColor', cfg.farbeISO, 'LineWidth', 1.2);
                hA = plot(x, W(iA, 1:nOkt), 's-', 'Color', cfg.farbeAPP, ...
                          'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
                d = 100 * (W(iA, 1:nOkt) - W(iI, 1:nOkt)) ./ W(iI, 1:nOkt);
                title(sprintf('%s   (\\Delta im Mittel %+.1f %%)', paar, ohne_nan(d.')));
                set(gca, 'XTick', x, 'XTickLabel', {'125', '250', '500', '1k', '2k', '4k'});
                xlim([0.5 nOkt + 0.5]); ylim([0.6 1.4]);
                if m == 1, ylabel([groesse{g} ' in s']); end
                if q == numel(quellen), xlabel('Oktavband in Hz'); end
            end
        end
        legend([hI hA], {'NTi + Dodekaeder', 'iPhone + JBL'}, 'Location', 'southeast');
        sgtitle([groesse{g} ' pro Positionspaar (Hauptmessungen; LS3 = Setup 5)']);
        speichere_plot(fig, cfg.ergebnisOrdner, sprintf('%d_%s_pro_paar', 4 + g, lower(groesse{g})), cfg.zeigeFenster);
    end
end

% Einzelabbildung pro Paar: T20 und T30, Marker nach xi eingefaerbt
[palette, ~, xiNamen] = farbe_xi([]);
zeilen = {};
for q = 1:numel(quellen)
    for m = 1:numel(mikros)
        paar = [quellen{q} '-' mikros{m}];
        iI = hISO(strcmp({M(hISO).paar}, paar));
        iA = hAPP(strcmp({M(hAPP).paar}, paar));
        if isempty(iI) || isempty(iA)
            continue
        end
        if cfg.plot.paare
            fig = figure('Name', paar, 'Position', [100 100 1300 500]);
            for g = 1:2
                W = werte{g};
                XI = xiWerte{g};
                subplot(1, 2, g); hold on; grid on; box on;
                hI = plot(x, W(iI, 1:nOkt), '--', 'Color', cfg.farbeISO, 'LineWidth', 1.2);
                hA = plot(x, W(iA, 1:nOkt), '--', 'Color', cfg.farbeAPP, 'LineWidth', 1.2);
                scatter(x, W(iI, 1:nOkt), 70, farbe_xi(XI(iI, 1:nOkt)), 'o', ...
                        'filled', 'MarkerEdgeColor', 'k');
                scatter(x, W(iA, 1:nOkt), 70, farbe_xi(XI(iA, 1:nOkt)), 's', ...
                        'filled', 'MarkerEdgeColor', 'k');
                set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
                xlim([0.5 nOkt + 0.5]); ylim([0.6 1.4]);
                xlabel('Oktavband'); ylabel([groesse{g} ' in s']);
                title(sprintf('%s: %s', paar, groesse{g}));
            end
            % Legende: Systeme (Linien) und xi-Klassen (Farben)
            hX = zeros(1, size(palette, 1));
            for k = 1:size(palette, 1)
                hX(k) = plot(nan, nan, 'o', 'MarkerFaceColor', palette(k, :), ...
                             'MarkerEdgeColor', 'k', 'MarkerSize', 8);
            end
            legend([hI hA hX], [{['NTi ' M(iI).empfaenger ' + Dodekaeder (Setup ' num2str(M(iI).setup) ')'], ...
                    ['iPhone + JBL (Setup ' num2str(M(iA).setup) ')']}, xiNamen], ...
                   'Location', 'eastoutside');
            speichere_plot(fig, paarOrdner, ['vergleich_' paar], cfg.zeigeFenster);
        end

        for b = 1:nB
            zeilen(end+1, :) = {paar, cfg.bandName{b}, ...
                T20(iI, b), T20(iA, b), 100 * (T20(iA, b) - T20(iI, b)) / T20(iI, b), ...
                T30(iI, b), T30(iA, b), 100 * (T30(iA, b) - T30(iI, b)) / T30(iI, b), ...
                xi30(iI, b), xi30(iA, b)}; %#ok<SAGROW>
        end
    end
end
tabPaare = cell2table(zeilen, 'VariableNames', {'Paar', 'Band', ...
    'T20_NTi_s', 'T20_iPhone_s', 'T20_Diff_Prozent', ...
    'T30_NTi_s', 'T30_iPhone_s', 'T30_Diff_Prozent', ...
    'xi30_NTi_Promille', 'xi30_iPhone_Promille'});
writetable(tabPaare, fullfile(cfg.ergebnisOrdner, 'vergleich_pro_paar.csv'));

%% 10 Werte der App-Ausgabe gegen die Referenz ---------------------------
% Bisher wurden auch die iPhone-IRs mit diesem Skript ausgewertet. Ein
% Nutzer der App sieht aber die Werte, die die App (BMR-Backend) selbst
% ausgibt (Spalten app_T20_.../app_T30_... in takes.csv). Hier werden drei
% Dinge verglichen, jeweils auf denselben 12 Paaren:
%   NTi      : Referenz, mit diesem Skript ausgewertet
%   iPhone-IR: iPhone + JBL, mit diesem Skript ausgewertet (Messkette)
%   App      : was die App selbst anzeigt (Messkette + App-Auswertung)

TappW = {vertcat(M.T20_app), vertcat(M.T30_app)};    % nur Oktaven 1..nOkt
farbeAusgabe = [0.00 0.45 0.74];
x = 1:nOkt;

if cfg.plot.abb7
    fig7 = figure('Name', 'App-Ausgabe', 'Position', [120 120 1300 850]);
end
zeilen = {};
for g = 1:2
    W = werte{g}(:, 1:nOkt);           % dieses Skript
    A = TappW{g};                      % App-Ausgabe

    mI = nan(1, nOkt); kI = mI; mE = mI; mA = mI;
    dE = mI; kE = mI; dA = mI; kA = mI; dAE = mI;
    for b = 1:nOkt
        [mI(b), sI, nI] = ohne_nan(W(hISO, b));
        kI(b) = t_quantil(0.975, nI - 1) * sI / sqrt(nI);
        mE(b) = ohne_nan(W(hAPP, b));
        mA(b) = ohne_nan(A(hAPP, b));
        % gepaart, in % der Referenz
        pE = 100 * (W(pAPP, b) - W(pISO, b)) ./ W(pISO, b);
        pA = 100 * (A(pAPP, b) - W(pISO, b)) ./ W(pISO, b);
        [dE(b), s, n] = ohne_nan(pE); kE(b) = t_quantil(0.975, n - 1) * s / sqrt(n);
        [dA(b), s, nA] = ohne_nan(pA); kA(b) = t_quantil(0.975, max(nA - 1, 1)) * s / sqrt(nA);
        if nA < 2, kA(b) = NaN; end
        % App-Ausgabe gegen dieselbe iPhone-IR mit diesem Skript
        dAE(b) = ohne_nan(100 * (A(hAPP, b) - W(hAPP, b)) ./ W(hAPP, b));

        zeilen(end+1, :) = {cfg.bandName{b}, groesse{g}, mI(b), kI(b), ...
            mE(b), mA(b), nA, dE(b), kE(b), dA(b), kA(b), dAE(b)}; %#ok<SAGROW>
    end

    if cfg.plot.abb7
        % oben: Nachhallzeit ueber der Frequenz
        subplot(2, 2, g); hold on; grid on; box on;
        h1 = errorbar(x - 0.12, mI, kI, 'o-');
        set(h1, 'Color', cfg.farbeISO, 'MarkerFaceColor', cfg.farbeISO, 'LineWidth', 1.2);
        h2 = plot(x, mE, 's-');
        set(h2, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
        h3 = plot(x + 0.12, mA, 'd-');
        set(h3, 'Color', farbeAusgabe, 'MarkerFaceColor', farbeAusgabe, 'LineWidth', 1.2);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([0.6 1.4]);
        ylabel([groesse{g} ' in s']);
        title([groesse{g} ': Mittel der 12 Paare']);
        if g == 2
            legend([h1 h2 h3], {'NTi + Dodekaeder (\pm 95-%-KI)', ...
                'iPhone + JBL, IR mit diesem Skript', 'Ausgabe der App'}, ...
                'Location', 'southeast');
        end

        % unten: gepaarte Abweichung von der Referenz in %
        subplot(2, 2, 2 + g); hold on; grid on; box on;
        hJ = fill([0.5 nOkt+0.5 nOkt+0.5 0.5], 100 * cfg.jnd * [-1 -1 1 1], ...
                  [0.85 0.92 0.85], 'EdgeColor', 'none');
        plot([0.5 nOkt + 0.5], [0 0], 'k');
        h4 = errorbar(x - 0.08, dE, kE, 's');
        set(h4, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
        h5 = errorbar(x + 0.08, dA, kA, 'd');
        set(h5, 'Color', farbeAusgabe, 'MarkerFaceColor', farbeAusgabe, 'LineWidth', 1.2);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([-20 20]);
        xlabel('Oktavband'); ylabel(['\Delta' groesse{g} ' zur Referenz in %']);
        title([groesse{g} ': gepaarte Abweichung, Mittel \pm 95-%-KI']);
        if g == 2
            legend([hJ h4 h5], {'JND \pm 5 %', 'iPhone-IR mit diesem Skript', ...
                'Ausgabe der App'}, 'Location', 'southwest');
        end
    end
end
if cfg.plot.abb7
    sgtitle('Ausgabe der App gegen NTi-Referenz');
    speichere_plot(fig7, cfg.ergebnisOrdner, '7_app_ausgabe', cfg.zeigeFenster);
end

tabApp = cell2table(zeilen, 'VariableNames', {'Band', 'Groesse', ...
    'NTi_mittel_s', 'NTi_KI95_s', 'iPhoneIR_mittel_s', 'App_mittel_s', ...
    'n_App', 'iPhoneIR_Diff_Prozent', 'iPhoneIR_KI95_Prozent', ...
    'App_Diff_Prozent', 'App_KI95_Prozent', 'App_vs_iPhoneIR_Prozent'});
disp(tabApp);
writetable(tabApp, fullfile(cfg.ergebnisOrdner, 'app_ausgabe_vergleich.csv'));

%% 11 Werte des IEM-Analyzers: NTi gegen iPhone --------------------------
% Wie Abb. 3 und 4, aber mit den T20/T30-Werten, die der IEM-Analyzer
% berechnet hat (Spalten T20_.../T30_... in takes.csv), statt mit den
% Werten aus diesem Skript. Beide Systeme sind damit vom selben, fremden
% Programm ausgewertet. Die Mittelwerte aus diesem Skript sind gestrichelt
% zum Vergleich eingezeichnet.
% Hinweis: Der Analyzer liefert nur Oktaven (kein breitbandiger Wert) und
% fuer manche iPhone-IRs kein T30 (dort NaN, wird ausgelassen).

TanaW = {vertcat(M.T20_ana), vertcat(M.T30_ana)};    % nur Oktaven 1..nOkt
x = 1:nOkt;

if cfg.plot.abb8
    fig8 = figure('Name', 'IEM-Analyzer', 'Position', [130 130 1300 850]);
end
zeilen = {};
for g = 1:2
    A = TanaW{g};                      % Analyzer
    W = werte{g}(:, 1:nOkt);           % dieses Skript

    mI = nan(1, nOkt); kI = mI; lo = mI; hi = mI; mA = mI;
    nIv = mI; nAv = mI; dA = mI; kA = mI; nP = mI; mIs = mI; mAs = mI; dS = mI;
    for b = 1:nOkt
        [mI(b), sI, nIv(b)] = ohne_nan(A(hISO, b));
        kI(b) = t_quantil(0.975, max(nIv(b) - 1, 1)) * sI / sqrt(nIv(b));
        lo(b) = min(A(hISO, b)); hi(b) = max(A(hISO, b));
        [mA(b), ~, nAv(b)] = ohne_nan(A(hAPP, b));
        % gepaart, in % der Referenz (beides Analyzer)
        dp = 100 * (A(pAPP, b) - A(pISO, b)) ./ A(pISO, b);
        [dA(b), s, nP(b)] = ohne_nan(dp);
        kA(b) = t_quantil(0.975, max(nP(b) - 1, 1)) * s / sqrt(nP(b));
        if nP(b) < 2, kA(b) = NaN; end
        % zum Vergleich: dieses Skript
        mIs(b) = ohne_nan(W(hISO, b));
        mAs(b) = ohne_nan(W(hAPP, b));
        dS(b) = ohne_nan(100 * (W(pAPP, b) - W(pISO, b)) ./ W(pISO, b));

        zeilen(end+1, :) = {cfg.bandName{b}, groesse{g}, nIv(b), mI(b), kI(b), ...
            nAv(b), mA(b), nP(b), dA(b), kA(b), mIs(b), mAs(b), dS(b)}; %#ok<SAGROW>
    end

    if cfg.plot.abb8
        % oben: Nachhallzeit ueber der Frequenz (wie Abb. 3)
        subplot(2, 2, g); hold on; grid on; box on;
        ok = ~isnan(lo);
        hR = fill([x(ok) fliplr(x(ok))], [lo(ok) fliplr(hi(ok))], ...
                  [0.88 0.88 0.88], 'EdgeColor', 'none');
        hI = errorbar(x - 0.1, mI, kI, 'o-');
        set(hI, 'Color', cfg.farbeISO, 'MarkerFaceColor', cfg.farbeISO, 'LineWidth', 1.2);
        hE = plot(x + 0.1, A(hAPP, :), '.');
        set(hE, 'Color', cfg.hellAPP, 'MarkerSize', 10);
        hA = plot(x + 0.1, mA, 's-');
        set(hA, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.2);
        hSI = plot(x, mIs, '--');
        set(hSI, 'Color', cfg.farbeISO, 'LineWidth', 0.8);
        hSA = plot(x, mAs, '--');
        set(hSA, 'Color', cfg.farbeAPP, 'LineWidth', 0.8);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([0.6 1.5]);
        ylabel([groesse{g} ' in s']);
        title([groesse{g} ' laut IEM-Analyzer']);
        if g == 2
            legend([hR hI hE(1) hA hSI hSA], {'Spannweite NTi (Analyzer)', ...
                'Mittel NTi \pm 95-%-KI (Analyzer)', 'iPhone einzeln (Analyzer)', ...
                'Mittel iPhone (Analyzer)', 'Mittel NTi (dieses Skript)', ...
                'Mittel iPhone (dieses Skript)'}, 'Location', 'southeast');
        end

        % unten: gepaarte Abweichung iPhone - NTi in % (wie Abb. 4)
        subplot(2, 2, 2 + g); hold on; grid on; box on;
        hJ = fill([0.5 nOkt+0.5 nOkt+0.5 0.5], 100 * cfg.jnd * [-1 -1 1 1], ...
                  [0.85 0.92 0.85], 'EdgeColor', 'none');
        plot([0.5 nOkt + 0.5], [0 0], 'k');
        for b = 1:nOkt
            dp = 100 * (A(pAPP, b) - A(pISO, b)) ./ A(pISO, b);
            hP = plot(b - 0.08 + 0.12 * (rand(size(dp)) - 0.5), dp, '.');
            set(hP, 'Color', cfg.hellAPP, 'MarkerSize', 12);
        end
        hM = errorbar(x - 0.08, dA, kA, 's');
        set(hM, 'Color', cfg.farbeAPP, 'MarkerFaceColor', cfg.farbeAPP, 'LineWidth', 1.5);
        hS = plot(x + 0.12, dS, 'o');
        set(hS, 'Color', cfg.farbeISO, 'LineWidth', 1.2);
        set(gca, 'XTick', x, 'XTickLabel', cfg.bandName(1:nOkt));
        xlim([0.5 nOkt + 0.5]); ylim([-20 20]);
        xlabel('Oktavband'); ylabel(['\Delta' groesse{g} ' in %']);
        title([groesse{g} ': iPhone minus NTi, gleiche Position (Analyzer)']);
        if g == 2
            legend([hJ hP hM hS], {'JND \pm 5 %', 'einzelnes Paar (Analyzer)', ...
                'Mittel \pm 95-%-KI (Analyzer)', 'Mittel (dieses Skript)'}, ...
                'Location', 'southwest');
        end
    end
end
if cfg.plot.abb8
    sgtitle('Nachhallzeit mit den Werten des IEM-Analyzers');
    speichere_plot(fig8, cfg.ergebnisOrdner, '8_analyzer_vergleich', cfg.zeigeFenster);
end

tabAna = cell2table(zeilen, 'VariableNames', {'Band', 'Groesse', ...
    'n_NTi', 'NTi_mittel_s', 'NTi_KI95_s', 'n_iPhone', 'iPhone_mittel_s', ...
    'n_Paare', 'gepaart_Diff_Prozent', 'gepaart_KI95_Prozent', ...
    'Skript_NTi_mittel_s', 'Skript_iPhone_mittel_s', 'Skript_Diff_Prozent'});
disp(tabAna);
writetable(tabAna, fullfile(cfg.ergebnisOrdner, 'analyzer_vergleich.csv'));

fprintf('\nFertig. Ergebnisse in "%s".\n', cfg.ergebnisOrdner);
