#! /usr/bin/bash

# Directory
# Update Packages
# Git Clone - Download
# Pyhton Virtual environment
# Install the Pyhton Dependencies
# Run the Model
# Execute WSGI as a Linux SystemD service
# Run nginx as Linux Systemd service
# Enable services

set -e
export APP_DIR="/opt/intent-app"
sudo mkdir $APP_DIR
cd $APP_DIR

apt update  -y
apt install -y git python3 python3-pip python3-venv nginx

git clone  https://github.com/iam-veeramalla/Intent-classifier-model.git .

python3 -m venv .venv
source .venv/bin/activate

python3 -m pip install -r requirements.txt

python3 model/train.py

# configure gunicorn systemd service
cat >/etc/systemd/system/intent_gunicorn.service <<'EOF'
[Unit]
Descriptin=Gunicorn instance for Intenet Classifier
After=network.target

[Service]
User=ubuntu
Group=ubuntu
WorkingDirectory=/opt/intent-app
Environment="PATH=/opt/intent-app/.venv/bin"
ExecStart=/opt/intent-app/.venv/bin/gunicorn --workers 3 --bind 127.0.0.1:6000 wsgi:app
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# configure nginx reverse proxy (default config will be overwritten)
cat >/etc/nginx/conf.d/intent_app.conf <<'EOF'
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://127.0.0.1:6000/predict;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_connect_timeout 60s;
        proxy_read_timeout 120s;
    }
}
EOF

# Remove default site if present to avoid duplicate default_server collision
if [ -L /etc/nginx/sites-enabled/default ] || [ -f /etc/nginx/sites-enabled/default ]; then
  rm -f /etc/nginx/sites-enabled/default || true
fi

# start & enable services
systemctl daemon-reload
systemctl enable intent_gunicorn
systemctl start intent_gunicorn
systemctl enable nginx
systemctl restart nginx



