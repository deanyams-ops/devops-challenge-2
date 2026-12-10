
pipeline {
    agent any

    environment {
        AWS_REGION = 'us-east-2'
        ECR_REPOSITORY = 'hello-world-app'
        ECR_REGISTRY = '876875539344.dkr.ecr.us-east-2.amazonaws.com'
        EKS_CLUSTER = 'hello-world-eks'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }
stage('Validate Helm Chart') {
            steps {
                sh '''
                    helm lint ./helm/hello-world
                '''
            }
        }
        stage('Build Docker Image') {
            steps {
                sh '''
                    docker build --platform linux/amd64 \
                      -t ${ECR_REGISTRY}/${ECR_REPOSITORY}:${BUILD_NUMBER} \
                      ./app
                '''
            }
        }

        stage('Login to Amazon ECR') {
            steps {
                sh '''
                    aws ecr get-login-password \
                      --region ${AWS_REGION} | \
                    docker login \
                      --username AWS \
                      --password-stdin ${ECR_REGISTRY}
                '''
            }
        }

        stage('Push Image to ECR') {
            steps {
                sh '''
                    docker push \
                      ${ECR_REGISTRY}/${ECR_REPOSITORY}:${BUILD_NUMBER}
                '''
            }
        }

        stage('Deploy to EKS with Helm') {
            steps {
                sh '''
                    aws eks update-kubeconfig \
                      --region ${AWS_REGION} \
                      --name ${EKS_CLUSTER}

                    helm upgrade --install hello-world ./helm/hello-world \
                      --namespace default \
                      --set image.repository=${ECR_REGISTRY}/${ECR_REPOSITORY} \
                      --set image.tag=${BUILD_NUMBER} \
                      --take-ownership
                '''
            }
        }
    }

    post {
        success {
            echo 'SUCCESS: Application built, pushed to ECR, and deployed to EKS!'
        }
        failure {
            echo 'FAILURE: Check the Jenkins console output for details.'
        }
    }
}
