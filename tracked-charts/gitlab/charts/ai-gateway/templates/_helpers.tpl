{{/*
Expand the name of the chart.
*/}}
{{- define "ai-gateway.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "ai-gateway.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "ai-gateway.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "ai-gateway.labels" -}}
{{- include "ai-gateway.labelsFor" (list . (include "ai-gateway.selectorLabels" .)) }}
{{- end }}

{{- define "ai-gateway.labelsFor" -}}
{{- $root := index . 0 -}}
helm.sh/chart: {{ include "ai-gateway.chart" $root }}
{{ index . 1 }}
{{- with include "ai-gateway.appVersion" $root }}
app.kubernetes.io/version: {{ . | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ $root.Release.Service }}
{{- end }}

{{/*
The AI Gateway image tag actually deployed: image.tag when set, otherwise the chart appVersion.
Both Deployments and the version label use it, so they can't drift apart.
*/}}
{{- define "ai-gateway.imageTag" -}}
{{- .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
ai-gateway.imageTag made into a valid label value. A digest (tag@sha256:...) is dropped,
any other character a label can't hold (such as "+") becomes "_", the value is cut
to 63 characters, and it must start and end alphanumeric.
regexReplaceAll takes the input as its second argument, so it can't be piped into.
*/}}
{{- define "ai-gateway.appVersion" -}}
{{- $v := include "ai-gateway.imageTag" . -}}
{{- $v = regexReplaceAll "@.*$" $v "" -}}
{{- $v = regexReplaceAll "[^A-Za-z0-9._-]" $v "_" -}}
{{- $v = regexReplaceAll "^[^A-Za-z0-9]+" $v "" | trunc 63 -}}
{{- regexReplaceAll "[^A-Za-z0-9]+$" $v "" -}}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "ai-gateway.selectorLabels" -}}
app.kubernetes.io/name: {{ include "ai-gateway.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "ai-gateway.api.fullname" -}}
{{- printf "%s-api" (include "ai-gateway.fullname" . | trunc 59 | trimSuffix "-") }}
{{- end }}

{{- define "ai-gateway.legacyService.enabled" -}}
{{- $l := .Values.legacyService | default dict -}}
{{- if hasKey $l "enabled" }}{{ $l.enabled }}{{ else }}true{{ end -}}
{{- end -}}

{{/*
The Services the chart's Ingresses and routes send traffic to: the deprecated combined
Service while legacyService.enabled, otherwise each Deployment's own Service.
*/}}
{{- define "ai-gateway.api.serviceName" -}}
{{- if eq (include "ai-gateway.legacyService.enabled" .) "true" }}
{{- include "ai-gateway.fullname" . }}
{{- else }}
{{- include "ai-gateway.api.fullname" . }}
{{- end }}
{{- end }}

{{- define "ai-gateway.duoWorkflow.serviceName" -}}
{{- if eq (include "ai-gateway.legacyService.enabled" .) "true" }}
{{- include "ai-gateway.fullname" . }}
{{- else }}
{{- include "ai-gateway.duoWorkflow.fullname" . }}
{{- end }}
{{- end }}

{{/*
Duo Workflow Service names and labels. Its selector must not match the AI Gateway
Deployment's selector (immutable, ai-gateway.selectorLabels), so the name label differs.
The base is cut to 50 characters before the suffix so the result fits 63 and keeps it.
*/}}
{{- define "ai-gateway.duoWorkflow.fullname" -}}
{{- printf "%s-duo-workflow" (include "ai-gateway.fullname" . | trunc 50 | trimSuffix "-") }}
{{- end }}

{{- define "ai-gateway.duoWorkflow.selectorLabels" -}}
app.kubernetes.io/name: {{ printf "%s-duo-workflow" (include "ai-gateway.name" . | trunc 50 | trimSuffix "-") }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "ai-gateway.duoWorkflow.labels" -}}
{{- include "ai-gateway.labelsFor" (list . (include "ai-gateway.duoWorkflow.selectorLabels" .)) }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "ai-gateway.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "ai-gateway.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
GitLab URL
*/}}
{{- define "ai-gateway.gitlab.url" -}}
{{- .Values.gitlab.url }}
{{- end }}

{{/*
GitLab API URL
*/}}
{{- define "ai-gateway.gitlab.apiUrl" -}}
{{- .Values.gitlab.apiUrl }}
{{- end }}

{{/*
Secret AIGW aigwSigningKey key helper
*/}}
{{- define "ai-gateway.aigwSigningKey.secret" -}}
{{- (.Values.aigwSigningKey).secret | default ""}}
{{- end }}

{{- define "ai-gateway.aigwSigningKey.key" -}}
{{- (.Values.aigwSigningKey).key | default "" }}
{{- end }}

{{/*
Secret AIGW aigwValidationKey key helper
*/}}
{{- define "ai-gateway.aigwValidationKey.secret" -}}
{{- (.Values.aigwValidationKey).secret | default ""}}
{{- end }}

{{- define "ai-gateway.aigwValidationKey.key" -}}
{{- (.Values.aigwValidationKey).key | default "" }}
{{- end }}

{{/*
Secret AIGW duoWorkflowSigningKey key helper
*/}}
{{- define "ai-gateway.duoWorkflowSigningKey.secret" -}}
{{- (.Values.duoWorkflowSigningKey).secret | default ""}}
{{- end }}

{{- define "ai-gateway.duoWorkflowSigningKey.key" -}}
{{- (.Values.duoWorkflowSigningKey).key | default "" }}
{{- end }}

{{/*
Secret AIGW duoWorkflowValidationKey key helper
*/}}
{{- define "ai-gateway.duoWorkflowValidationKey.secret" -}}
{{- (.Values.duoWorkflowValidationKey).secret | default ""}}
{{- end }}

{{- define "ai-gateway.duoWorkflowValidationKey.key" -}}
{{- (.Values.duoWorkflowValidationKey).key | default "" }}
{{- end }}

{{- define "ai-gateway.ingress.enabled" -}}
{{- and .Values.ingress.enabled (not .Values.ingress.gitlabIngressEnabled) }}
{{- end }}

{{- define "ai-gateway.ingress.grpc.enabled" -}}
{{- and .Values.ingress.enabled .Values.duoWorkflow.enabled (not .Values.ingress.gitlabIngressEnabled) }}
{{- end }}

{{/*
Image pull secrets - merges global.image.pullSecrets from the parent GitLab chart
with the chart-local imagePullSecrets, mirroring the parent chart's
"gitlab.image.pullSecrets" helper. Both lists must be `- name: <secret>` entries.
A copy of this helper lives in charts/grpc-tls-proxy/templates/_helpers.tpl.
*/}}
{{- define "ai-gateway.imagePullSecrets" -}}
{{- $secrets := concat (default (list) ((.Values.global).image).pullSecrets) (default (list) .Values.imagePullSecrets) -}}
{{- range $secrets }}
- name: {{ .name }}
{{- end }}
{{- end }}
