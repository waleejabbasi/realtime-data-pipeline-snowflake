resource "aws_security_group" "pipeline_sg" {
  name        = "pipeline-sg"
  description = "SSH, Jupyter, NiFi access"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8888
    to_port     = 8888
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8443
    to_port     = 8443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "ec2_s3_role" {
  name = "ec2-s3-access-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Action = "sts:AssumeRole", Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy_attachment" "s3_access" {
  role       = aws_iam_role.ec2_s3_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2-s3-instance-profile"
  role  = aws_iam_role.ec2_s3_role.name
}

resource "aws_instance" "pipeline_server" {
  ami                    = "ami-0e2c8caa4b6378d8c"   # Ubuntu 22.04 us-east-1 (agar dusra region use karo to sahi AMI id nikalna: aws ec2 describe-images)
  instance_type          = "t3.small"
  key_name               = "pipeline-key"
  vpc_security_group_ids = [aws_security_group.pipeline_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  tags = { Name = "JupyterNiFiServer" }
}

output "ec2_public_ip" {
  value = aws_instance.pipeline_server.public_ip
}

output "s3_bucket_name" {
  value = aws_s3_bucket.data_pipeline_bucket.bucket
}