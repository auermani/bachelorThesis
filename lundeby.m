function [nc, rauschen_dB, komp, info] = lundeby(h, fs)
%LUNDEBY  Schnittpunkt Abklingkurve/Grundrauschen nach Lundeby et al. (1995).
%   [nc, rauschen_dB, komp, info] = lundeby(h, fs)
%
%   h   : bandgefilterte IR ab dem Onset (Spaltenvektor)
%   fs  : Abtastrate in Hz
%
%   nc          : Index, an dem die Schroeder-Integration abgeschnitten wird
%   rauschen_dB : geschaetzter Rauschpegel (10*log10 der mittleren Energie)
%   komp        : Kompensation C fuer die abgeschnittene Restenergie
%                 (wird zur EDC addiert, ISO 3382-1, 5.3.3 / Lundeby)
%   info        : Struktur mit Dynamikbereich und Abklingrate (fuer Kontrolle)
%
%   Ablauf (Lundeby, Vigran, Bietz & Vorlaender, Acustica 81, 1995):
%    1. Energiehuelle in Intervallen von 10 ms mitteln.
%    2. Rauschen aus den letzten 10 % schaetzen.
%    3. Gerade von 0 dB bis 10 dB ueber dem Rauschen anpassen,
%       Schnittpunkt mit dem Rauschpegel bestimmen.
%    4. Intervalllaenge so waehlen, dass 5 Intervalle auf 10 dB Abfall kommen.
%    5. Iterieren: Rauschen ab 10 dB Abfall hinter dem Schnittpunkt
%       schaetzen, Gerade im Bereich 5 dB bis 25 dB ueber dem Rauschen
%       anpassen, neuen Schnittpunkt bestimmen.

e = h(:).^2;
N = numel(e);

% --- 1./2. Erste Schaetzung --------------------------------------------
[t_env, L_env] = huelle(e, fs, round(0.010 * fs));
rauschen = mean(e(round(0.9 * N):end));
rauschen_dB = 10*log10(rauschen + realmin);

% --- 3. Erste Regression von 0 dB (Maximum) bis Rauschen + 10 dB -------
[~, iMax] = max(L_env);
iEnde = find(L_env(iMax:end) < rauschen_dB + 10, 1, 'first') + iMax - 1;
if isempty(iEnde) || iEnde - iMax < 2
    % Kein Abfall ueber das Rauschen erkennbar: nichts abschneiden
    nc = N; komp = 0;
    info = struct('dynamik_dB', max(L_env) - rauschen_dB, 'steigung_dBs', NaN, 'ok', false);
    return
end
[a, b] = gerade(t_env(iMax:iEnde), L_env(iMax:iEnde));
tc = (rauschen_dB - a) / b;               % Schnittpunkt in s

% --- 4./5. Iteration -----------------------------------------------------
ok = true;
for it = 1:5
    % Intervall: 5 Intervalle pro 10 dB Abfall (Lundeby: 3..10)
    dt10 = -10 / b;                       % Zeit fuer 10 dB Abfall in s
    nInt = max(round(dt10 / 5 * fs), round(0.002 * fs));
    [t_env, L_env] = huelle(e, fs, nInt);

    % Rauschen ab "Schnittpunkt + 10 dB Abfall", mindestens letzte 10 %
    nR = min(round((tc + dt10) * fs), round(0.9 * N));
    nR = max(nR, 1);
    rauschen = mean(e(nR:end));
    rauschen_dB = 10*log10(rauschen + realmin);

    % Regressionsbereich: 25 dB bis 5 dB ueber dem Rauschen
    % (nach oben hoechstens bis -5 dB unter dem Maximum)
    Lmax = max(L_env);
    oben  = min(rauschen_dB + 25, Lmax - 5);
    unten = rauschen_dB + 5;
    [~, iMax] = max(L_env);
    i1 = find(L_env(iMax:end) <= oben,  1, 'first') + iMax - 1;
    i2 = find(L_env(iMax:end) <= unten, 1, 'first') + iMax - 1;
    if isempty(i1) || isempty(i2) || i2 - i1 < 2
        ok = false;
        break
    end
    [a, b] = gerade(t_env(i1:i2), L_env(i1:i2));
    if b >= 0
        ok = false;
        break
    end
    tc_neu = (rauschen_dB - a) / b;
    konvergiert = abs(tc_neu - tc) < 0.001 * tc;
    tc = tc_neu;
    if konvergiert
        break
    end
end

nc = min(max(round(tc * fs), 1), N);

% --- Kompensation der abgeschnittenen Energie --------------------------
% Annahme: hinter nc klingt die Energie exponentiell mit der Steigung b
% weiter ab:  E(t) = 10^((a + b t)/10).  Integral von tc bis unendlich,
% in Sample-Einheiten (Summe ueber e) umgerechnet mit fs.
k = -b * log(10) / 10;                    % Abklingkonstante in 1/s
if ok && k > 0
    komp = fs * 10^((a + b * nc/fs) / 10) / k;
else
    komp = 0;
end

info = struct('dynamik_dB', max(L_env) - rauschen_dB, ...
              'steigung_dBs', b, 'ok', ok);
end

% ------------------------------------------------------------------------
function [t, L] = huelle(e, fs, nInt)
% Energie in nicht ueberlappenden Intervallen der Laenge nInt mitteln.
nBl = floor(numel(e) / nInt);
E = mean(reshape(e(1:nBl*nInt), nInt, nBl), 1).';
L = 10*log10(E + realmin);
t = ((0:nBl-1).' + 0.5) * nInt / fs;     % Intervallmitte in s
end

function [a, b] = gerade(t, L)
% Lineare Regression L = a + b*t
p = polyfit(t(:), L(:), 1);
b = p(1);
a = p(2);
end
