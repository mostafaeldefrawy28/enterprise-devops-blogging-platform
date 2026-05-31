{{/*
Expand the chart name.
*/}}
{{- define "enterprise-devops-blogging-platform.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a fully qualified app name.
*/}}
{{- define "enterprise-devops-blogging-platform.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Common labels.
*/}}
{{- define "enterprise-devops-blogging-platform.labels" -}}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version | replace "+" "_" }}
{{ include "enterprise-devops-blogging-platform.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/component: web
app.kubernetes.io/part-of: enterprise-devops-blogging-platform
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/owner: mostafa-mansor-eldefrawy
{{- end -}}

{{/*
Selector labels must stay stable across upgrades.
*/}}
{{- define "enterprise-devops-blogging-platform.selectorLabels" -}}
app.kubernetes.io/name: {{ include "enterprise-devops-blogging-platform.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Service account name.
*/}}
{{- define "enterprise-devops-blogging-platform.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "enterprise-devops-blogging-platform.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{/*
Database secret name.
*/}}
{{- define "enterprise-devops-blogging-platform.dbSecretName" -}}
{{- if .Values.database.existingSecret -}}
{{- .Values.database.existingSecret -}}
{{- else -}}
{{- include "enterprise-devops-blogging-platform.fullname" . -}}
{{- end -}}
{{- end -}}

{{/*
Target namespace name for optional Namespace template.
*/}}
{{- define "enterprise-devops-blogging-platform.namespace" -}}
{{- default .Release.Namespace .Values.namespace.name -}}
{{- end -}}
