resource "test" "expr" {
  sum = 1 + 2
  product = 3 * 4
  is_big = 10 > 5
  enabled = true && false
  size = true ? "large" : "small"
  upper_name = upper("hello")
  region = var.region
  first = var.list[0]
  cidrs = [for s in var.subnets : s.cidr]
  mapping = {for k, v in var.map : k => upper(v)}
  greeting = "Hello, ${var.name}!"
  ids = aws_instance.web[*].id
  negated = -5
  inverted = !true
  doc = <<EOT
hello world
EOT
}
