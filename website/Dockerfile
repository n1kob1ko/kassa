# Liefert die fertige Seite aus: index.html, app.js, 404.html, robots.txt, fonts/ und img/. Gebaut wird vorher mit `node build.mjs`.
FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY index.html app.js 404.html robots.txt /srv/
COPY fonts /srv/fonts
COPY img /srv/img
