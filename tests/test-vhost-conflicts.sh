#!/usr/bin/env bash
set -Eeuo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
source <(sed -n '/^check_vhost_conflicts() {$/,/^validate_tls_paths() {$/p' "$project_dir/install.sh" | sed '$d')

site=/etc/apache2/sites-available/people-directory.conf
enabled_site=/etc/apache2/sites-enabled/people-directory.conf
apache2ctl() {
    if [[ ${dump_error:-false} == true ]]; then return 1; fi
    printf '%s\n' "$dump"
}

expect_allowed() {
    if ! check_vhost_conflicts "$1"; then
        echo "Expected $1 to be allowed." >&2
        exit 1
    fi
}

expect_blocked() {
    if check_vhost_conflicts "$1" 2>/dev/null; then
        echo "Expected $1 to be blocked." >&2
        exit 1
    fi
}

dump=$(cat <<'EOF'
VirtualHost configuration:
*:80 is a NameVirtualHost
         default server default.example (/etc/apache2/sites-enabled/000-default.conf:1)
         port 80 namevhost default.example (/etc/apache2/sites-enabled/000-default.conf:1)
         port 80 namevhost portal.example.com (/etc/apache2/sites-enabled/z-other.conf:1)
                 alias alias.example.com
                 wild alias *.shared.example.com
*:443 is a NameVirtualHost
         default server default.example (/etc/apache2/sites-enabled/000-default.conf:5)
         port 443 namevhost default.example (/etc/apache2/sites-enabled/000-default.conf:5)
         port 443 namevhost portal.example.com (/etc/apache2/sites-enabled/z-other.conf:5)
                 alias alias.example.com
                 wild alias *.shared.example.com
ServerRoot: "/etc/apache2"
EOF
)
expect_allowed people.example.com
expect_blocked portal.example.com
expect_blocked ALIAS.EXAMPLE.COM
expect_blocked app.shared.example.com

dump=$(cat <<'EOF'
VirtualHost configuration:
*:443 portal.example.com (/etc/apache2/sites-enabled/z-other.conf:1)
EOF
)
expect_blocked people.example.com

dump=$(cat <<'EOF'
VirtualHost configuration:
*:80 default.example (/etc/apache2/sites-enabled/000-default.conf:1)
*:443 people.example.com (/etc/apache2/sites-enabled/people-directory.conf:5)
EOF
)
expect_allowed people.example.com

dump=$(cat <<'EOF'
VirtualHost configuration:
*:80 default.example (/etc/apache2/sites-enabled/000-default.conf:1)
*:8080 is a NameVirtualHost
         port 8080 namevhost people.example.com (/etc/apache2/sites-enabled/z-other.conf:1)
                 alias people.example.com
EOF
)
expect_allowed people.example.com

dump='VirtualHost configuration:'
expect_allowed people.example.com
dump_error=true
expect_blocked people.example.com
echo "Virtual host conflict checks passed."
