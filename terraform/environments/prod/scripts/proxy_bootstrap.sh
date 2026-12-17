#!/bin/bash

export MINECRAFT_INSTANCE_ID="${minecraft_instance_id}"
export REGION="${region}"

# Setup environment for Minecraft proxy script
dnf install -y python3
python3 -m venv /opt/venv
/opt/venv/bin/pip install --upgrade pip boto3

dnf install -y amazon-cloudwatch-agent

mkdir -p /opt/aws/amazon-cloudwatch-agent/etc
cat <<'EOF' > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
${cloudwatch_config}
EOF

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
-a fetch-config \
-m ec2 \
-c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
-s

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
ExecStart=/opt/venv/bin/python /opt/minecraft_proxy.py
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