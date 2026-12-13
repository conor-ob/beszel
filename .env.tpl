# Rendered into the host's .env on the Mac by conor-ob/homelab's playbook:
#   op inject --in-file .env.tpl --out-file .env
# Only 1Password references and plain settings live here (README "Secrets").

# App data (backed up), outside this repo
CONFIG_ROOT=/srv/appdata/beszel

# The first user, created only on a hub with no app data
BESZEL_USER_EMAIL=op://Homelab/beszel/username
BESZEL_USER_PASSWORD=op://Homelab/beszel/password

# The hub's SSH key, an SSH Key item. The agent accepts only its public half.
# Quoted, because the private key spans several lines.
BESZEL_HUB_PUBLIC_KEY=op://Homelab/beszel hub key/public key
BESZEL_HUB_PRIVATE_KEY="op://Homelab/beszel hub key/private key?ssh-format=openssh"
