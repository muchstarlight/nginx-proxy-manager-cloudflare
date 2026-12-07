ARG NPM_VERSION=2.17.1
FROM jc21/nginx-proxy-manager:${NPM_VERSION}

# Prevent pip from contacting PyPI at runtime just to check for a newer pip release
ENV PIP_DISABLE_PIP_VERSION_CHECK=1

# Pre-install ONLY the Cloudflare Certbot DNS plugin via NPM's official installer
# so the installed package and dependency versions strictly match this upstream release.
# Then re-run the same installer completely offline (PIP_NO_INDEX=1) and verify
# Certbot registers the dns-cloudflare plugin, proving runtime works without PyPI access.
RUN export CERTBOT_VERSION="$(/opt/certbot/bin/certbot --version | grep -Eo '[0-9]+(\.[0-9]+)+')" \
	&& test -n "${CERTBOT_VERSION}" \
	&& node /app/scripts/install-certbot-plugins cloudflare \
	&& PIP_NO_INDEX=1 node /app/scripts/install-certbot-plugins cloudflare \
	&& /opt/certbot/bin/certbot plugins \
		--config-dir /tmp/cb-conf \
		--work-dir /tmp/cb-work \
		--logs-dir /tmp/cb-logs \
		| grep -q "dns-cloudflare" \
	&& rm -rf /tmp/cb-conf /tmp/cb-work /tmp/cb-logs
