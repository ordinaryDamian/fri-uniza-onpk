{{/* Selektory musia zostať stabilné pri upgrade. */}}
{{- define "backend.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "backend.labels" -}}
{{ include "backend.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: tasklist
app.kubernetes.io/component: {{ .Chart.Name }}
environment: {{ .Values.environment | quote }}
{{- end }}

{{- define "backend.appVersion" -}}
{{- if and .Values.appVersion (ne .Values.appVersion .Values.image.tag) -}}
{{- fail "appVersion musí byť prázdna alebo zhodná s image.tag" -}}
{{- end -}}
{{- .Values.image.tag -}}
{{- end }}
