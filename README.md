# DevOps Challenge 2 --- Hello World on Amazon EKS

A containerized Hello World application deployed to Amazon EKS using
Terraform, Docker, Amazon ECR, Helm, and a Jenkins CI/CD pipeline.

> **Project status:** The application has been deployed successfully
> through Jenkins and is publicly reachable through an AWS Application
> Load Balancer. The EKS managed node group is configured for 1--4
> `t3.small` workers. The AWS account's current On-Demand Standard vCPU
> quota is 8, which prevented the fourth worker from launching during
> testing. This limitation is documented below.

## Architecture

1.  Source code and deployment configuration are stored in a private
    GitHub repository.
2.  Jenkins checks out the `main` branch and validates the Helm chart.
3.  Jenkins builds an AMD64 Docker image and authenticates to Amazon ECR
    using its EC2 instance role.
4.  Jenkins pushes the image to ECR using the Jenkins build number as
    its image tag.
5.  Jenkins updates kubeconfig for EKS and deploys the chart using Helm.
6.  A Kubernetes Service exposes the application inside the cluster.
7.  An internet-facing AWS Application Load Balancer routes HTTP traffic
    through an Ingress resource.
8.  Kubernetes HPA adjusts application replicas based on CPU and memory.
    Cluster Autoscaler adjusts the managed worker group within its
    configured limits.

## Technology stack

-   AWS: VPC, public subnets, EKS, EC2, IAM, ECR, Auto Scaling,
    Application Load Balancer
-   Infrastructure as Code: Terraform
-   Containers: Docker
-   Orchestration: Kubernetes / Amazon EKS
-   Packaging and deployment: Helm
-   CI/CD: Jenkins Pipeline
-   Source control: Git and GitHub
-   Application: Node.js and Express

## Repository structure

``` text
.
├── app/
│   ├── Dockerfile
│   ├── package.json
│   └── server.js
├── helm/
│   └── hello-world/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── deployment.yaml
│           ├── hpa.yaml
│           ├── ingress.yaml
│           └── service.yaml
├── jenkins/
│   ├── install-jenkins.sh
│   ├── main.tf
│   ├── providers.tf
│   └── variables.tf
├── kubernetes/
│   ├── app-deployment.yaml
│   ├── app-hpa.yaml
│   ├── app-ingress.yaml
│   ├── app-service.yaml
│   ├── cluster-autoscaler-values.yaml
│   └── jenkins-rbac.yaml
├── terraform/
│   ├── autoscaler-iam.tf
│   ├── main.tf
│   ├── outputs.tf
│   ├── providers.tf
│   └── variables.tf
├── Jenkinsfile
└── README.md
```

Terraform state files, saved plans, credentials, and local dependency
directories should remain excluded from Git using `.gitignore`.

## Application

The Express application listens on port `3001` and responds to HTTP
requests at `/`:

``` text
Hello, World! Welcome to DevOps Challenge 2.
```

The Dockerfile uses `node:22-alpine`. The Jenkins pipeline builds for
`linux/amd64`, matching the EKS worker-node architecture.

## AWS infrastructure

  Setting                   Configuration
  ------------------------- ------------------------------
  AWS Region                `us-east-2` (US East, Ohio)
  EKS cluster               `hello-world-eks`
  Kubernetes version        `1.37`
  Worker instance type      `t3.small`
  Managed node group        `general`
  Desired/minimum workers   `1`
  Maximum workers           `4`
  VPC CIDR                  `10.0.0.0/16`
  Public subnets            `10.0.1.0/24`, `10.0.2.0/24`
  NAT Gateway               Disabled
  ECR repository            `hello-world-app`
  Kubernetes namespace      `default`

The EKS cluster has public and private API endpoints enabled. The public
endpoint is restricted to the configured administrator IP range. Review
and update that CIDR if the administrator's public IP changes.

The Jenkins host is a separate `t3.medium` EC2 instance with a 20 GB
encrypted gp3 volume. It uses an EC2 IAM role and Systems Manager
Session Manager rather than inbound SSH.

## Deploy with Terraform

Run these commands from the relevant Terraform directory. Review the
plan before applying it.

``` bash
cd terraform
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

The Jenkins host is managed separately:

``` bash
cd jenkins
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

Do not commit Terraform state files, saved plan files, credentials, or
private keys. Keep state securely managed.

## Build and publish the Docker image

The ECR repository is:

``` text
876875539344.dkr.ecr.us-east-2.amazonaws.com/hello-world-app
```

Example local build for EKS worker architecture:

``` bash
docker buildx build --platform linux/amd64 \
  -t 876875539344.dkr.ecr.us-east-2.amazonaws.com/hello-world-app:1.0 \
  --push ./app
```

Authenticate to ECR from a principal with the required ECR permissions:

``` bash
aws ecr get-login-password --region us-east-2 \
  | docker login --username AWS --password-stdin \
    876875539344.dkr.ecr.us-east-2.amazonaws.com
```

The Jenkins pipeline performs the build, authentication, and push
automatically. It tags images with the Jenkins `BUILD_NUMBER`.

## Deploy to Kubernetes with Helm

Configure kubectl for the cluster:

``` bash
aws eks update-kubeconfig --region us-east-2 --name hello-world-eks
```

Validate and render the chart:

``` bash
helm lint ./helm/hello-world
helm template hello-world ./helm/hello-world
```

Deploy or upgrade the release:

``` bash
helm upgrade --install hello-world ./helm/hello-world \
  --namespace default \
  --set image.repository=876875539344.dkr.ecr.us-east-2.amazonaws.com/hello-world-app \
  --set image.tag=1.0
```

Check the release and Kubernetes resources:

``` bash
helm list
kubectl get deployment,pods,service,ingress
kubectl get hpa
kubectl get nodes
```

## Jenkins CI/CD pipeline

The `Jenkinsfile` defines these stages:

1.  **Checkout** --- checks out the GitHub repository.
2.  **Validate Helm Chart** --- runs `helm lint ./helm/hello-world`.
3.  **Build Docker Image** --- builds an AMD64 image tagged with the
    Jenkins build number.
4.  **Login to Amazon ECR** --- obtains an ECR login password using the
    Jenkins EC2 instance role.
5.  **Push Image to ECR** --- publishes the image to `hello-world-app`.
6.  **Deploy to EKS with Helm** --- updates kubeconfig and runs
    `helm upgrade --install`.

The Jenkins job uses the GitHub repository's `main` branch and the
`Jenkinsfile` at the repository root. The GitHub token is stored in
Jenkins Credentials; it must never be committed to this repository.

A successful pipeline run was recorded as **Build #4**, which pushed
image tag `4` and upgraded Helm release `hello-world` to revision `2`.

## Autoscaling and validation

### Horizontal Pod Autoscaler

The Helm chart configures an HPA with:

  Setting                       Value
  --------------------------- -------
  Minimum replicas                  2
  Maximum replicas                 12
  CPU utilization target          50%
  Memory utilization target       50%

Metrics Server was installed and verified with `kubectl top nodes` and
`kubectl top pods`.

Useful checks:

``` bash
kubectl get hpa
kubectl describe hpa hello-world-hpa
kubectl top nodes
kubectl top pods
```

A load test demonstrated HPA scale-up from 2 to 4 replicas. During a
later test, additional replicas became Pending because the
topology-spread requirement and available node count did not permit
scheduling all requested replicas. The temporary load-generator
deployment was deleted after testing.

### Cluster Autoscaler

Cluster Autoscaler was installed using Helm and configured to discover
the `hello-world-eks` node group through AWS Auto Scaling tags and an
IAM role associated with the Kubernetes service account.

Scale-up and scale-down were observed during testing. The worker group
is configured with a minimum of 1 and maximum of 4 nodes. The cluster
successfully reached 3 Ready worker nodes during testing. The current
observed state after the load test returned to 2 Ready workers.

Useful checks:

``` bash
kubectl get nodes
kubectl get pods -n kube-system | grep cluster-autoscaler
kubectl logs -n kube-system \
  cluster-autoscaler-aws-cluster-autoscaler-76d6b49998-m48jz \
  --tail=100
```

### Pod distribution constraint

The Deployment template uses a topology spread constraint with
`maxSkew: 1`, `topologyKey: kubernetes.io/hostname`, and
`whenUnsatisfiable: DoNotSchedule`. The committed configuration also has
`minDomains: 4`.

This encourages even distribution across eligible nodes but is **not a
hard maximum of three application pods per node**. A strict per-node cap
was not independently implemented or verified. The four-node /
twelve-replica arrangement should therefore not be represented as a
proven hard per-node limit.

## Public endpoint

The application was verified through the internet-facing Application
Load Balancer:

[Open the Hello World
application](http://k8s-default-hellowor-5a0139db35-1756589171.us-east-2.elb.amazonaws.com)

Expected response:

``` text
Hello, World! Welcome to DevOps Challenge 2.
```

The ALB hostname can change if the Ingress or load balancer is
recreated. To retrieve the current hostname:

``` bash
kubectl get ingress hello-world-ingress
```

## Known limitation

The AWS account's On-Demand Standard instance vCPU quota was **8 vCPUs**
during testing. The Jenkins `t3.medium` uses 2 vCPUs and each `t3.small`
worker uses 2 vCPUs. With Jenkins and three workers running, the account
had consumed the full 8-vCPU quota.

The fourth worker launch failed with:

``` text
VcpuLimitExceeded
You have requested more vCPU capacity than your current vCPU limit of 8 allows.
```

An increase to 16 vCPUs was requested from AWS Service Quotas, but AWS
required further investigation and the increase was not approved during
project completion. Consequently:

-   The managed node group is configured for a maximum of four workers.
-   Three workers were successfully reached and verified during testing.
-   The fourth worker could not be launched under the available quota.
-   Full four-node capacity and twelve-pod distribution were not
    verified.

This is an account quota limitation, not evidence that the configured
node-group maximum is four in practice.

## Security and cost notes

-   Never commit GitHub personal access tokens, AWS access keys,
    passwords, Terraform state, or private keys.
-   Jenkins uses an EC2 IAM role for AWS access and Systems Manager
    Session Manager for host administration.
-   Jenkins UI access is restricted by its security-group ingress rule.
-   The EKS API public endpoint is restricted to the configured
    administrator CIDR.
-   NAT Gateway is disabled in this environment to avoid its ongoing
    hourly and data-processing charges.
-   EC2 instances, EKS control plane, Application Load Balancer, data
    transfer, and other provisioned AWS resources can continue to incur
    charges while running.
-   Review running resources and capture required evidence before
    deleting or stopping infrastructure.

## Project evidence

Suggested evidence to include with the submission:

-   Jenkins dashboard showing successful Build #3 and Build #4.
-   Build #4 console output showing image push and Helm release upgrade.
-   Browser showing the public Hello World response.
-   `kubectl get nodes` showing Ready workers.
-   `kubectl get hpa` showing 2--12 replicas and 50% CPU / memory
    targets.
-   Cluster Autoscaler logs and scale-up / scale-down evidence.
-   AWS Service Quotas request or Auto Scaling activity showing the
    `VcpuLimitExceeded` limitations.
