# This is the web server
resource "aws_instance" "web" {
  # AMI for us-east-1
  ami = "ami-abc123" # pinned version

  # This comment is floating because of blank line below

  instance_type = "t2.micro"
}
