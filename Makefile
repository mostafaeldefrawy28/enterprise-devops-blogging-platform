APP_NAME ?= enterprise-devops-blogging-platform
AWS_REGION ?= us-east-1
AWS_ENDPOINT_URL ?= http://localhost:4566
LOCALSTACK_ACCOUNT_ID ?= 000000000000
LOCALSTACK_REGISTRY ?= $(LOCALSTACK_ACCOUNT_ID).dkr.ecr.$(AWS_REGION).localhost.localstack.cloud:4566
LOCALSTACK_IMAGE_REPOSITORY ?= $(LOCALSTACK_REGISTRY)/$(APP_NAME)
LOCALSTACK_COMPOSE ?= docker compose -f docker-compose.yml -f docker-compose.localstack.yml
LOCAL_REGISTRY ?= localhost:5000
KIND_CLUSTER ?= edbp-local
KUBE_LOCAL_PROVIDER ?= minikube
KUBE_LOCAL_NAMESPACE ?= enterprise-devops-blogging-local
LOCALSTACK_EKS_CLUSTER_NAME ?= enterprise-devops-local-eks
LOCALSTACK_EKS_CONTEXT ?= arn:aws:eks:$(AWS_REGION):000000000000:cluster/$(LOCALSTACK_EKS_CLUSTER_NAME)

.PHONY: localstack-up localstack-pro-up localstack-bootstrap localstack-down docker-build local-registry-up local-registry-down local-registry-push localstack-login localstack-push localstack-eks-up localstack-eks-create localstack-eks-deploy kind-create kind-load-image minikube-create minikube-load-image helm-localstack-install helm-localstack-health helm-localstack-uninstall

localstack-up:
	$(LOCALSTACK_COMPOSE) up -d localstack postgres

localstack-pro-up:
	test -n "$$LOCALSTACK_AUTH_TOKEN" || (echo "LOCALSTACK_AUTH_TOKEN is required for LocalStack Pro" >&2; exit 1)
	LOCALSTACK_IMAGE=localstack/localstack-pro $(LOCALSTACK_COMPOSE) up -d --force-recreate localstack

localstack-bootstrap:
	AWS_REGION=$(AWS_REGION) AWS_ENDPOINT_URL=$(AWS_ENDPOINT_URL) scripts/localstack/bootstrap.sh

localstack-down:
	$(LOCALSTACK_COMPOSE) down -v

docker-build:
	docker build -t $(APP_NAME):local .

local-registry-up:
	docker inspect edbp-local-registry >/dev/null 2>&1 || docker run -d --restart=always -p 5000:5000 --name edbp-local-registry registry:2

local-registry-down:
	docker rm -f edbp-local-registry || true

local-registry-push: docker-build local-registry-up
	docker tag $(APP_NAME):local $(LOCAL_REGISTRY)/$(APP_NAME):local
	docker push $(LOCAL_REGISTRY)/$(APP_NAME):local

localstack-login:
	aws --endpoint-url=$(AWS_ENDPOINT_URL) ecr get-login-password --region $(AWS_REGION) | docker login --username AWS --password-stdin $(LOCALSTACK_REGISTRY)

localstack-push:
	test -n "$$LOCALSTACK_AUTH_TOKEN" || (echo "LOCALSTACK_AUTH_TOKEN is required because LocalStack ECR requires Pro in this workflow" >&2; exit 1)
	$(MAKE) docker-build
	LOCALSTACK_IMAGE=localstack/localstack-pro LOCALSTACK_SERVICES=sts,ecr $(LOCALSTACK_COMPOSE) up -d --force-recreate localstack
	AWS_REGION=$(AWS_REGION) AWS_ENDPOINT_URL=$(AWS_ENDPOINT_URL) LOCALSTACK_CREATE_ECR=true scripts/localstack/bootstrap.sh
	docker tag $(APP_NAME):local $(LOCALSTACK_IMAGE_REPOSITORY):local
	aws --endpoint-url=$(AWS_ENDPOINT_URL) ecr get-login-password --region $(AWS_REGION) | docker login --username AWS --password-stdin $(LOCALSTACK_REGISTRY)
	docker push $(LOCALSTACK_IMAGE_REPOSITORY):local

localstack-eks-up:
	test -n "$$LOCALSTACK_AUTH_TOKEN" || (echo "LOCALSTACK_AUTH_TOKEN is required because LocalStack EKS requires a licensed Pro/Ultimate workflow" >&2; exit 1)
	LOCALSTACK_IMAGE=localstack/localstack-pro LOCALSTACK_SERVICES=sts,ec2,iam,eks EKS_START_K3D_LB_INGRESS=1 $(LOCALSTACK_COMPOSE) up -d --force-recreate localstack postgres

localstack-eks-create:
	AWS_REGION=$(AWS_REGION) AWS_ENDPOINT_URL=$(AWS_ENDPOINT_URL) scripts/localstack/eks-create.sh

localstack-eks-deploy:
	kubectl config get-contexts "$(LOCALSTACK_EKS_CONTEXT)" >/dev/null 2>&1 || (echo "LocalStack EKS context not found: $(LOCALSTACK_EKS_CONTEXT). Your LocalStack license may not include EKS, or make localstack-eks-create failed. Use minikube/kind instead." >&2; exit 1)
	$(MAKE) docker-build
	scripts/localstack/eks-deploy.sh

kind-create:
	kind get clusters | grep -qx $(KIND_CLUSTER) || kind create cluster --name $(KIND_CLUSTER)

kind-load-image: docker-build
	kind load docker-image $(APP_NAME):local --name $(KIND_CLUSTER)

minikube-create:
	minikube status >/dev/null 2>&1 || minikube start

minikube-load-image: docker-build
	minikube image load $(APP_NAME):local

helm-localstack-install:
	KUBE_LOCAL_PROVIDER=$(KUBE_LOCAL_PROVIDER) KUBE_LOCAL_NAMESPACE=$(KUBE_LOCAL_NAMESPACE) IMAGE_REPOSITORY=$(APP_NAME) IMAGE_TAG=local scripts/local/kubernetes-deploy.sh

helm-localstack-health:
	KUBE_LOCAL_NAMESPACE=$(KUBE_LOCAL_NAMESPACE) scripts/local/kubernetes-health.sh

helm-localstack-uninstall:
	helm uninstall $(APP_NAME) -n $(KUBE_LOCAL_NAMESPACE) || true
