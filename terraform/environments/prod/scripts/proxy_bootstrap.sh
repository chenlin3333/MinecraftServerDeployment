#!/bin/bash

export MINECRAFT_INSTANCE_ID="${minecraft_instance_id}"
export REGION="${region}"

python3 -m pip install boto3

cat <<EOF > /opt/minecraft_proxy.py
${proxy_script}
EOF
chmod +x /opt/minecraft_proxy.py

cat <<EOF > /etc/systemd/system/minecraft_proxy.service
[Unit]
Description=Monitor Minecraft Server player count
After=minecraft_server.service

[Service]
User=root
ExecStart=/usr/bin/python3 /opt/minecraft_proxy.py
Restart=on-failure

Environment="INSTANCE_ID=$MINECRAFT_INSTANCE_ID"
Environment="REGION=$REGION"
Environment="PYTHONUNBUFFERED=1"

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now minecraft_proxy
sudo systemctl start minecraft_proxy