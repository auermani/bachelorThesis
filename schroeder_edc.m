function [edc_dB, t, info] = schroeder_edc(h, fs)
%SCHROEDER_EDC  Energy Decay Curve (Schroeder-Rueckwaertsintegration).
%   [edc_dB, t, info] = schroeder_edc(h, fs)
%
%   h : bandgefilterte IR ab dem Onset (Spaltenvektor)
%
%   Die Integration startet nicht am Dateiende, sondern am Schnittpunkt mit
%   dem Grundrauschen (Lundeby), und die abgeschnittene Restenergie wird
%   addiert (ISO 3382-1, 5.3.3). Sonst knickt die EDC am Ende nach oben
%   (Rauschen) und T30 wird zu lang.
%
%   edc_dB : EDC in dB, auf 0 dB bei t = 0 normiert (Laenge nc)
%   t      : Zeitachse in s
%   info   : Ausgabe von lundeby (Dynamikbereich, Schnittpunkt, ...)

[nc, rauschen_dB, komp, info] = lundeby(h, fs);
e = h(1:nc).^2;
edc = flipud(cumsum(flipud(e))) + komp;
edc_dB = 10*log10(edc / edc(1));
t = (0:nc-1).' / fs;

info.nc = nc;
info.tc = nc / fs;
info.rauschen_dB = rauschen_dB;
info.komp = komp;
info.e_gesamt = edc(1);   % Gesamtenergie inkl. Kompensation (fuer C50/C80)
end
