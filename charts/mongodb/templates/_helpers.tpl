{{/* Selektory musia zostať stabilné pri upgrade. */}}
{{- define "mongodb.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "mongodb.labels" -}}
{{ include "mongodb.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: tasklist
app.kubernetes.io/component: {{ .Chart.Name }}
environment: {{ .Values.environment | quote }}
{{- end }}
