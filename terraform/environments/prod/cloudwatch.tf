
resource "aws_cloudwatch_dashboard" "minecraft_infrastructure" {
  dashboard_name = "Minecraft-Infrastructure"

  dashboard_body = jsonencode({
    widgets = [

      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 24
        height = 6

        properties = {
          title  = "CPU Usage - Proxy and Minecraft Server"
          region = data.aws_region.current.region
          view   = "timeSeries"
          period = 60
          stat   = "Average"

          metrics = [
            [
              "Minecraft/Infrastructure",
              "cpu_usage_user",
              "InstanceId",
              aws_instance.server_proxy.id,
              "cpu",
              "cpu-total",
              { label = "Proxy - User CPU" }
            ],
            [
              "Minecraft/Infrastructure",
              "cpu_usage_user",
              "InstanceId",
              aws_instance.minecraft_server.id,
              "cpu",
              "cpu-total",
              { label = "Server - User CPU" }
            ],
            [
              "Minecraft/Infrastructure",
              "cpu_usage_system",
              "InstanceId",
              aws_instance.server_proxy.id,
              "cpu",
              "cpu-total",
              { label = "Proxy - System CPU" }
            ],
            [
              "Minecraft/Infrastructure",
              "cpu_usage_system",
              "InstanceId",
              aws_instance.minecraft_server.id,
              "cpu",
              "cpu-total",
              { label = "Server - System CPU" }
            ]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6

        properties = {
          title  = "Memory Usage - Proxy and Server"
          region = data.aws_region.current.region
          view   = "timeSeries"
          period = 60
          stat   = "Average"

          metrics = [
            [
              "Minecraft/Infrastructure",
              "mem_used_percent",
              "InstanceId",
              aws_instance.server_proxy.id,
              { label = "Proxy Memory (%)" }
            ],
            [
              "Minecraft/Infrastructure",
              "mem_used_percent",
              "InstanceId",
              aws_instance.minecraft_server.id,
              { label = "Server Memory (%)" }
            ]
          ]

          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 12
        width  = 12
        height = 6

        properties = {
          title  = "Root Disk Usage"
          region = data.aws_region.current.region
          view   = "timeSeries"
          period = 60
          stat   = "Average"

          metrics = [
            [
              "Minecraft/Infrastructure",
              "disk_used_percent",
              "InstanceId",
              aws_instance.server_proxy.id,
              "path",
              "/",
              "fstype",
              "xfs",
              { label = "Proxy Disk (%)" }
            ],
            [
              "Minecraft/Infrastructure",
              "disk_used_percent",
              "InstanceId",
              aws_instance.minecraft_server.id,
              "path",
              "/",
              "fstype",
              "xfs",
              { label = "Server Disk (%)" }
            ]
          ]

          yAxis = {
            left = {
              min = 0
              max = 100
            }
          }
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 18
        width  = 24
        height = 8

        properties = {
          title  = "Minecraft Proxy Logs"
          region = data.aws_region.current.region
          view   = "table"

          query = "SOURCE '/minecraft/proxy' | fields @timestamp, @logStream, @message | sort @timestamp desc | limit 100"
        }
      }
    ]
  })
}
