variable "name" {
  type    = string
  default = "world"
}

resource "aws_instance" "web" {
  ami           = "ami-abc123"
  instance_type = "t2.micro"
  count         = 3

  tags = {
    Name = "HelloWorld"
  }
}
