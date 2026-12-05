# кто и что

Ляхович Яков Александрович

ИПР дз 4 – облака

ожидаемое кол-во баллов : 9/10 (8/10 за критерии + 1 бонус за терраформ)

## на 4 балла

завел платежный акк, вот скрин из консольки

![скриншот из консоли я.облака](img/001.png)

## на 6 баллов

Сеть
![Сеть](img/003.png)

Подсеть
![Подсеть](img/004.png)

ВМ
![машинка](img/005.png)

подключался через cloud shell, сначала выдало что-то по типу "welcome to ubuntu". Результат выполнения команд:
![выполненные команды](img/002.png)

- Зона доступности – `ru-central1-a`
- Диапазон подсети IPv4 CIDR – `10.42.0.0/24`
- Внутренний IPv4-адрес – `10.42.0.25`
- Публичный IPv4-адрес – `51.250.94.229`
- Тип публичного IPv4-адреса – `Динамический`

## на 9 баллов

Схема:
```
                             |->  ipr-vm-1:8080
    Клиент -> балансировщик -|
                             |->  ipr-vm-2:8080
```                        

### Проверка что запросы на разные vmки

Отправил 10 запросов на балансировщик:

```
for i in {1..10}; do curl -fsS --max-time 10 "51.250.85.254:80/"; echo; done
```

получил: 

```
{"service": "hw4-api", "hostname": "vm-1"}
{"service": "hw4-api", "hostname": "vm-1"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-1"}
{"service": "hw4-api", "hostname": "vm-1"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-1"}
{"service": "hw4-api", "hostname": "vm-2"}
```

видно что разные +- случайно

### Проверка что если отказ одной vm

Зашел через интерфейс и остановил `ipr-vm-1`

провели через healthcheck что остановилось

![проверка остановки](img/006.png)

Повторяю команду из прошлого пункта и теперь получаю

```
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
{"service": "hw4-api", "hostname": "vm-2"}
```

### Проверка прямого доступа

с созданной в начале машинки `ipr-tachka` отправил запрос на внутренний IP одной из vm (vm-2)

![напрямую](img/007.png)

при том, что ip совпадает:

![ip второй виртуалки](img/008.png)

потому что в правилах безопасности задал вход для наших vm только от балансировщика

![правила безопасности](img/009.png)

### Terrform (на бонусный + 1 балл)

в папке `/terraform` написал простенький скрипт

чтобы запустить terraform код (в коде в locals указать конфиги и нужные адреса)

```
cd terraform
terraform init
terraform plan -out=ipr.tfplan
terraform apply ipr.tfplan
terraform destroy
```