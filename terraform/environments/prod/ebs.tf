resource "aws_ebs_volume" "minecraft_server_storage" {
  availability_zone = aws_instance.minecraft_server.availability_zone
  size              = var.storage_size
  type              = "gp3"

  tags = {
    Name   = "minecraft-server-storage"
    Backup = "true"
  }
}

resource "aws_volume_attachment" "minecraft_server_attachment" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.minecraft_server_storage.id
  instance_id = aws_instance.minecraft_server.id
}