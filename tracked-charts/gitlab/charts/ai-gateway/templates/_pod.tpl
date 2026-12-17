{{/*
Pod and container fields shared by the AI Gateway and Duo Workflow Service Deployments.
*/}}

{{- define "ai-gateway.pod.common" -}}
{{- $imagePullSecrets := include "ai-gateway.imagePullSecrets" . }}
{{- if $imagePullSecrets }}
imagePullSecrets:
  {{- $imagePullSecrets | trim | nindent 2 }}
{{- end }}
serviceAccountName: {{ include "ai-gateway.serviceAccountName" . }}
securityContext:
  {{- toYaml .Values.podSecurityContext | nindent 2 }}
{{- $certInit := include "gitlab.certificates.initContainer" . }}
{{- if $certInit }}
initContainers:
  {{- $certInit | nindent 2 }}
{{- end }}
{{- end }}

{{- define "ai-gateway.pod.volumesAndPlacement" -}}
volumes:
{{- with .Values.tls.secretName }}
  - name: ai-gateway-tls
    secret:
      secretName: {{ . }}
{{- end }}
{{- with .Values.volumes }}
  {{- toYaml . | nindent 2 }}
{{- end }}
  {{- include "gitlab.certificates.volumes" . | nindent 2 }}
{{- with .Values.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.affinity }}
affinity:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.tolerations }}
tolerations:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{- define "ai-gateway.container.volumeMounts" -}}
volumeMounts:
{{- if .Values.tls.secretName }}
  - name: ai-gateway-tls
    mountPath: /etc/ssl/ai-gateway
    readOnly: true
{{- end }}
{{- with .Values.volumeMounts }}
  {{- toYaml . | nindent 2 }}
{{- end }}
  {{- include "gitlab.certificates.volumeMount" . | nindent 2 }}
{{- end }}

{{- define "ai-gateway.container.envFrom" -}}
envFrom:
  - configMapRef:
      name: {{ template "ai-gateway.fullname" . }}
  {{- range .Values.extraConfigMapRefs }}
  - configMapRef:
      name: {{ .name }}
  {{- end }}
  - secretRef:
      name: {{ template "ai-gateway.fullname" . }}
  {{- range .Values.extraSecretRefs }}
  - secretRef:
      name: {{ .name }}
  {{- end }}
{{- end }}

{{/*
Chart-managed secret env followed by extraEnvironmentVariables, which must stay
last so that user-provided values take precedence over chart-managed values.
*/}}
{{- define "ai-gateway.container.env" -}}
{{- $aigwSigningKeySecret := (include "ai-gateway.aigwSigningKey.secret" .) -}}
{{- $aigwValidationKeySecret := (include "ai-gateway.aigwValidationKey.secret" .) -}}
{{- $duoWorkflowSigningKeySecret := (include "ai-gateway.duoWorkflowSigningKey.secret" .) -}}
{{- $duoWorkflowValidationKeySecret := (include "ai-gateway.duoWorkflowValidationKey.secret" .) -}}
{{- if (.Values.anthropicApiKey).secretKeyRef }}
- name: ANTHROPIC_API_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "anthroic key secret name is required" .Values.anthropicApiKey.secretKeyRef.name }}
      key: {{ required "anthroic key secret key is required" .Values.anthropicApiKey.secretKeyRef.key }}
{{- end }}
{{- if ((.Values.vertexTextModel).jsonKey).secretKeyRef }}
- name: AIGW_VERTEX_TEXT_MODEL__JSON_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "vertexTextModel json key secret name is required" .Values.vertexTextModel.jsonKey.secretKeyRef.name }}
      key: {{ required "vertexTextModel json key secret key is required" .Values.vertexTextModel.jsonKey.secretKeyRef.key }}
{{- end }}
{{- if $aigwSigningKeySecret }}
- name: AIGW_SELF_SIGNED_JWT__SIGNING_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "aigwSigningKey secret name is required" ( include "ai-gateway.aigwSigningKey.secret" . ) }}
      key: {{ required "aigwSigningKey secret key is required" ( include "ai-gateway.aigwSigningKey.key" . ) }}
{{- else }}
- name: AIGW_SELF_SIGNED_JWT__SIGNING_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "ai-gateway.fullname" . }}-jwt-keys
      key: aigwSigningKey
{{- end }}
{{- if $aigwValidationKeySecret }}
- name: AIGW_SELF_SIGNED_JWT__VALIDATION_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "aigwValidationKey secret name is required" ( include "ai-gateway.aigwValidationKey.secret" . ) }}
      key: {{ required "aigwValidationKey secret key is required" ( include "ai-gateway.aigwValidationKey.key" . ) }}
{{- else }}
- name: AIGW_SELF_SIGNED_JWT__VALIDATION_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "ai-gateway.fullname" . }}-jwt-keys
      key: aigwValidationKey
{{- end }}
{{- if $duoWorkflowSigningKeySecret }}
- name: DUO_WORKFLOW_SELF_SIGNED_JWT__SIGNING_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "duoWorkflowSigningKey secret name is required" ( include "ai-gateway.duoWorkflowSigningKey.secret" . ) }}
      key: {{ required "duoWorkflowSigningKey secret key is required" ( include "ai-gateway.duoWorkflowSigningKey.key" . ) }}
{{- else }}
- name: DUO_WORKFLOW_SELF_SIGNED_JWT__SIGNING_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "ai-gateway.fullname" . }}-jwt-keys
      key: duoWorkflowSigningKey
{{- end }}
{{- if $duoWorkflowValidationKeySecret }}
- name: DUO_WORKFLOW_SELF_SIGNED_JWT__VALIDATION_KEY
  valueFrom:
    secretKeyRef:
      name: {{ required "duoWorkflowValidationKey secret name is required" ( include "ai-gateway.duoWorkflowValidationKey.secret" . ) }}
      key: {{ required "duoWorkflowValidationKey secret key is required" ( include "ai-gateway.duoWorkflowValidationKey.key" . ) }}
{{- else }}
- name: DUO_WORKFLOW_SELF_SIGNED_JWT__VALIDATION_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "ai-gateway.fullname" . }}-jwt-keys
      key: duoWorkflowValidationKey
{{- end }}
{{- with .Values.extraEnvironmentVariables }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Duo Workflow Service probe: the user's probe, with a tcpSocket handler on the grpc
port when the user sets none. A TCP connect works on every image and under tls.secretName.
*/}}
{{- define "ai-gateway.duoWorkflow.probe" -}}
{{- $probe := deepCopy (.probe | default dict) -}}
{{- if not (or $probe.exec $probe.httpGet $probe.tcpSocket $probe.grpc) -}}
{{- $_ := set $probe "tcpSocket" (dict "port" "grpc") -}}
{{- end -}}
{{- toYaml $probe -}}
{{- end -}}

{{/*
Duo Workflow Service autoscaling: the top-level autoscaling block, overridden key by key.
*/}}
{{- define "ai-gateway.duoWorkflow.autoscaling" -}}
{{- $autoscaling := deepCopy .Values.autoscaling -}}
{{- range $key, $value := .Values.duoWorkflow.autoscaling -}}
{{- $_ := set $autoscaling $key $value -}}
{{- end -}}
{{- toYaml $autoscaling -}}
{{- end -}}
