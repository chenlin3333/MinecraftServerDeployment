# Minecraft Server Hosting on AWS

This repository deploys an on-demand Minecraft Java Edition server on AWS using Terraform. A public proxy keeps the player-facing endpoint available while the Minecraft EC2 instance is stopped, and starts the server instance when a player connects.

The infrastructure is designed for a single server in `us-east-1`, with server data stored on a persistent EBS volume and daily automated snapshots.

## Architecture

```mermaid
flowchart LR
    Player[Player] -->|TCP 25565| EIP[Elastic IP]
    EIP --> Proxy[Proxy EC2<br/>t4g.micro]
    Proxy -->|Describe and start instance| EC2API[AWS EC2 API]
    Proxy -->|TCP 25565| Minecraft[Minecraft EC2<br/>t4g.medium]
    Minecraft -->|ext4 mount| EBS[Persistent EBS volume]
    Minecraft --> Monitor[Idle monitor]
    Monitor -->|Stop when empty| EC2API
    Proxy --> CWLogs[CloudWatch logs]
    Proxy --> CWMetrics[CloudWatch metrics]
    Minecraft --> CWMetrics

    subgraph VPC["VPC 10.0.0.0/24"]
        Proxy
        Minecraft
        EBS
    end
```

### Request lifecycle

1. A player connects to the Elastic IP on TCP port `25565`.
2. The proxy EC2 instance accepts the connection.
3. The proxy checks the Minecraft EC2 instance state through the AWS EC2 API.
4. If the instance is stopped, the proxy starts it and waits for EC2 to enter the `running` state.
5. The proxy waits until the private Minecraft server accepts a TCP connection.
6. The proxy opens a connection to the Minecraft instance and forwards traffic in both directions.
7. The idle monitor on the Minecraft instance counts the players once per minute.
8. After the configured empty period, the idle monitor stops the Minecraft instance. The proxy remains running and is ready to start it again for the next player.

Stopping the server removes EC2 compute charges, while the persistent EBS volume, Elastic IP, proxy EC2 instance, snapshots, and CloudWatch usage may still incur charges.

## Repository layout

```text
.
├── .github/workflows/terraform-cicd.yml
└── terraform/environments/prod
    ├── terraform.tf          # Terraform Cloud backend and AWS provider
    ├── variables.tf          # Deployment variables and defaults
    ├── data.tf               # Amazon Linux AMI and AWS region lookup
    ├── vpc.tf                # VPC, subnet, routing, security groups, Elastic IP
    ├── ec2.tf                # Proxy and Minecraft EC2 instances
    ├── ebs.tf                # Persistent Minecraft data volume
    ├── iam.tf                # EC2 lifecycle policy and EBS backup policy
    ├── cloudwatch.tf         # Infrastructure dashboard
    ├── outputs.tf            # Public player-facing IP
    ├── cloudwatch/
    │   ├── proxy_cloudwatch_agent.json
    │   └── server_cloudwatch_agent.json
    └── scripts/
        ├── minecraft_proxy.py
        ├── proxy_bootstrap.sh
        ├── idle_monitor.py
        └── server_bootstrap.sh
```

## Infrastructure components

### Network

- A dedicated VPC with the `10.0.0.0/24` CIDR.
- A public subnet in `us-east-1a`.
- An internet gateway and default route to `0.0.0.0/0`.
- A stable Elastic IP associated with the proxy instance.
- The proxy security group allows public TCP traffic on port `25565` and SSH.
- The Minecraft security group allows port `25565` only from the proxy security group and allows SSH.

Players connect to the Elastic IP, not directly to the Minecraft instance.

### Proxy instance

The proxy is an ARM64 Amazon Linux 2023 `t4g.micro` instance.

The Terraform user-data bootstrap:

- installs Python and `boto3`;
- writes and starts `minecraft_proxy.py` as a `systemd` service;
- installs and configures the CloudWatch agent;
- configures the instance ID and region used for EC2 lifecycle operations.

`minecraft_proxy.py` is an asynchronous TCP relay. It uses an `asyncio` lock so concurrent player connections do not issue multiple start requests. It polls EC2 until the Minecraft instance is running or reaches a startup timeout, then waits for port `25565` and forwards both sides of the TCP connection.

### Minecraft instance

The Minecraft server is an ARM64 Amazon Linux 2023 `t4g.medium` instance running Amazon Corretto Java.

The server bootstrap:

- mounts the persistent EBS volume at `/mnt/minecraft/server`;
- formats the volume with ext4 on first use;
- installs Java and `mcstatus`;
- downloads `server.jar` from the configured Mojang URL;
- creates a dedicated `minecraft-user` account;
- creates `systemd` services for the Minecraft process and idle monitor;
- writes the initial EULA and server configuration.

The Minecraft JVM command uses the configured initial and maximum heap sizes. The default is 3 GB for both.

### Persistent storage

The repository creates a 20 GB `gp3` EBS volume by default and attaches it to `/dev/sdf`. It is mounted at `/mnt/minecraft/server`; this directory contains the server JAR, world, configuration, and other mutable server state.

AWS Data Lifecycle Manager creates a snapshot every 24 hours at `03:00` and retains seven snapshots. Backups are associated with the volume's `Backup=true` tag.

### Idle shutdown

The idle monitor runs on the Minecraft instance and checks the Minecraft player count every 60 seconds. It does not stop the instance immediately when it detects no players: it tracks the first empty observation and only stops the EC2 instance after the complete idle timeout.

The default idle timeout is five minutes. The instance is stopped through the AWS CLI, using the EC2 role attached to the server.

### IAM

Both EC2 instances share an instance profile with two sets of permissions:

- starting and stopping EC2 instances is allowed only for instances tagged `Name=Minecraft-Server-EC2`;
- instance descriptions are allowed;
- the CloudWatch Agent Server policy allows metrics and log publication.

The Data Lifecycle Manager role separately permits AWS to manage the Minecraft volume snapshots.

## CloudWatch observability

The CloudWatch agent publishes:

- CPU user/system usage;
- memory used percentage;
- root disk used percentage;

to the `Minecraft/Infrastructure` namespace, dimensioned by EC2 instance ID.

The infrastructure dashboard named `Minecraft-Infrastructure` displays proxy and server CPU and memory, root disk usage, and the `/minecraft/proxy` proxy log table.

The proxy and server logs are configured to retain 14 days:

- proxy: `/var/log/minecraft-proxy.log` in `/minecraft/proxy`;
- server: `/var/log/minecraft-server.log` in `/minecraft/server`;

## CI/CD

GitHub Actions runs [the Terraform workflow](.github/workflows/terraform-cicd.yml) for:

- pull requests targeting `main`;
- pushes to `main`;
- manual `workflow_dispatch` runs.

On pull requests and plan-mode manual runs, it runs:

```bash
terraform fmt -check -recursive -diff
terraform init
terraform plan
```

On pushes to `main` and apply-mode manual runs, it runs:

```bash
terraform fmt -check -recursive -diff
terraform init
terraform apply -auto-approve -input=false
```

### Connect

Use the Elastic IP output:

```text
<elastic-ip>:25565
```

The first connection starts the Minecraft EC2 instance and may require up to the proxy startup timeout plus the normal server startup time.



