function h = zeichne_mittel(m, farbe)
%ZEICHNE_MITTEL  Gemittelte EDC als Linie, +-1 Standardabweichung als Flaeche.
fill([m.t; flipud(m.t)], [m.dB + m.std_dB; flipud(m.dB - m.std_dB)], ...
     farbe, 'FaceAlpha', 0.2, 'EdgeColor', 'none');
h = plot(m.t, m.dB, 'Color', farbe, 'LineWidth', 2);
end
