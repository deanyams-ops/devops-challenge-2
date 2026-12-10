data "aws_ssm_parameter" "ubuntu_ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

data "aws_iam_policy_document" "jenkins_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "jenkins" {
  name               = "devops-challenge-2-jenkins-role"
  assume_role_policy = data.aws_iam_policy_document.jenkins_assume_role.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.jenkins.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "jenkins_aws_access" {
  name = "devops-challenge-2-jenkins-access"
  role = aws_iam_role.jenkins.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:DescribeRepositories"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer"
        ]
        Resource = "arn:aws:ecr:us-east-2:876875539344:repository/hello-world-app"
      },
      {
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster"
        ]
        Resource = "arn:aws:eks:us-east-2:876875539344:cluster/hello-world-eks"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "jenkins" {
  name = "devops-challenge-2-jenkins-profile"
  role = aws_iam_role.jenkins.name
}

resource "aws_security_group" "jenkins" {
  name        = "devops-challenge-2-jenkins-sg"
  description = "Restricted Jenkins web access"
  vpc_id      = data.aws_eks_cluster.target.vpc_config[0].vpc_id
  ingress {
    description = "Jenkins dashboard from approved IP"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "devops-challenge-2-jenkins-sg"
    Project = "DevOps-Challenge-2"
  }
}

resource "aws_instance" "jenkins" {
  ami                         = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type               = var.instance_type
  iam_instance_profile        = aws_iam_instance_profile.jenkins.name
  vpc_security_group_ids      = [aws_security_group.jenkins.id]
  subnet_id                   = "subnet-090d6697d967d991c"
  associate_public_ip_address = true
  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = file("${path.module}/install-jenkins.sh")

  user_data_replace_on_change = true

  tags = {
    Name        = "devops-challenge-2-jenkins"
    Project     = "DevOps-Challenge-2"
    Environment = "Development"
  }
}

# Read the existing EKS cluster details
data "aws_eks_cluster" "target" {
  name = "hello-world-eks"
}

# Allow Jenkins to reach the private EKS API endpoint
resource "aws_vpc_security_group_ingress_rule" "jenkins_to_eks" {
  security_group_id            = data.aws_eks_cluster.target.vpc_config[0].cluster_security_group_id
  referenced_security_group_id = aws_security_group.jenkins.id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "Allow Jenkins to access the EKS Kubernetes API"
}

# Give Jenkins an EKS identity without granting cluster-admin
resource "aws_eks_access_entry" "jenkins" {
  cluster_name      = "hello-world-eks"
  principal_arn     = aws_iam_role.jenkins.arn
  kubernetes_groups = ["jenkins-deployer"]
  type              = "STANDARD"
}
