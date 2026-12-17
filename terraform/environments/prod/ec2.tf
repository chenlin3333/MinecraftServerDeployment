resource "aws_instance" "server_proxy" {
  ami                  = data.aws_ami.aws_linux_ami.id
  instance_type        = "t4g.nano"
  availability_zone    = var.availability_zone
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

  user_data = templatefile("${path.module}/scripts/proxy_bootstrap.sh", {
    region                = data.aws_region.current.region
    minecraft_instance_id = aws_instance.minecraft_server.id
    proxy_script          = file("${path.module}/scripts/minecraft_proxy.py")
    cloudwatch_config     = file("${path.module}/cloudwatch/proxy_cloudwatch_agent.json")
  })

  user_data_replace_on_change = true
  subnet_id                   = aws_subnet.public_subnet.id

  vpc_security_group_ids = [
    aws_security_group.server_proxy_sg.id
  ]

  tags = {
    Name = "Server-Proxy-EC2"
  }
}

resource "aws_instance" "minecraft_server" {
  ami                  = data.aws_ami.aws_linux_ami.id
  instance_type        = "t4g.medium"
  availability_zone    = var.availability_zone
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

  user_data = templatefile("${path.module}/scripts/server_bootstrap.sh", {
    java_version         = var.java_version
    minecraft_server_url = var.minecraft_server_url
    initial_ram_size     = var.initial_ram_size
    max_ram_size         = var.max_ram_size
    idle_timeout         = var.idle_timeout
    server_address       = aws_eip.minecraft_server_eip.public_ip
    region               = data.aws_region.current.region
    idle_monitor_script  = file("${path.module}/scripts/idle_monitor.py")
    cloudwatch_config     = file("${path.module}/cloudwatch/server_cloudwatch_agent.json")
  })

  user_data_replace_on_change = true

  subnet_id = aws_subnet.public_subnet.id

  vpc_security_group_ids = [
    aws_security_group.minecraft_server_sg.id
  ]

  tags = {
    Name = "Minecraft-Server-EC2"
  }
}