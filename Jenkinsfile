// Sipariş Masası CI/CD.
//  TARGET=local : test + image build + Trivy (AWS'ye dokunmaz)
//  TARGET=aws   : + ECR push + Git'e image etiketi (GitOps) + Argo CD + smoke test
// Jenkins dağıtım yapmaz; yalnızca Git'teki istenen sürümü değiştirir. EKS'e
// uygulayan Argo CD'dir.
properties([
  disableConcurrentBuilds(),
  parameters([
    choice(name: 'TARGET', choices: ['local', 'aws'], description: 'local: sadece build/tarama, aws: EKS GitOps dağıtımı'),
    booleanParam(name: 'SIMULATE_CANARY_FAILURE', defaultValue: false, description: 'web-app canary bilerek 503 dönsün; Argo Rollouts geri alsın')
  ])
])

node {
  stage('Checkout') {
    checkout scm
    env.REVISION = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
  }
  stage('Test') {
    sh '''
      set -eu
      for service in user-service order-service web-app; do
        npm ci --prefix "services/$service"
        npm test --prefix "services/$service"
      done
    '''
  }
  env.DEMO_TARGET = params.TARGET ?: 'local'
  stage('Build and scan') {
    sh 'bash ops/aws-demo/images.sh "$DEMO_TARGET" "$REVISION"'
  }
  if (env.DEMO_TARGET == 'aws') {
    stage('GitOps release') {
      sh 'bash ops/aws-demo/gitops-release.sh "$REVISION" "$SIMULATE_CANARY_FAILURE"'
    }
  }
}
