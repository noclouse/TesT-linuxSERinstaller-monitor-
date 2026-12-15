# Grafana 关键配置（由 install.sh 渲染生成，@xxx@ 为占位符）

[server]
http_port = @GRAFANA_PORT@

[users]
default_language = zh-Hans
allow_sign_up = false

[security]
admin_user = admin
admin_password = admin

[smtp]
# 邮件通知默认关闭。启用需填写下列各项后重启 grafana-server。
# enabled = true
# host = smtp.qq.com:465
# user = your_account@qq.com
# password = <SMTP 授权码>
# from_address = your_account@qq.com
# from_name = Grafana
# skip_verify = true
enabled = false

[alerting]
# 使用 Grafana 内置告警引擎，不引入 Alertmanager
enabled = true
