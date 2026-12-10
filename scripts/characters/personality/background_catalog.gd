extends RefCounted
## Each bonus has a biographical explanation; all identifiers are stable.
const PROFESSIONS := [
	{"id":"mechanic","name":"Автомеханик","min_age":20,"skills":{"mechanics":11,"construction":5},"life":"Работа в автомастерской: ремонт двигателей, инструментов и кузовов."},
	{"id":"nurse","name":"Медицинский работник","min_age":21,"skills":{"medicine":12,"social":4},"life":"Работа в больнице: уход за пациентами и первая помощь."},
	{"id":"electrician","name":"Электрик","min_age":20,"skills":{"mechanics":10,"construction":5},"life":"Обслуживание электросетей, поиск неисправностей и монтаж оборудования."},
	{"id":"student","name":"Студент","min_age":18,"max_age":29,"skills":{"social":3},"life":"Учёба и небольшие подработки, без длительного профессионального опыта."},
	{"id":"cook","name":"Повар","min_age":19,"skills":{"cooking":12},"life":"Работа на кухне, хранение продуктов и приготовление больших порций."},
	{"id":"guard","name":"Охранник","min_age":21,"skills":{"melee":8,"shooting":7,"social":3},"life":"Работа в охране, тренировки с оружием и деэскалация конфликтов."},
	{"id":"veterinarian","name":"Ветеринар","min_age":24,"skills":{"medicine":9,"social":3},"life":"Работа в ветеринарной клинике, обработка ран и уход за животными."},
	{"id":"carpenter","name":"Плотник","min_age":20,"skills":{"construction":12,"mechanics":4},"life":"Ремонт домов, столярные работы и обращение с ручным инструментом."},
	{"id":"teacher","name":"Учитель","min_age":22,"skills":{"social":11},"life":"Работа в школе, обучение и разрешение конфликтов."},
	{"id":"warehouse_worker","name":"Работник склада","min_age":18,"skills":{"mechanics":4,"construction":3},"life":"Учёт и перемещение грузов, сборка стеллажей, мелкий ремонт."},
	{"id":"driver","name":"Водитель","min_age":20,"skills":{"mechanics":7,"social":3},"life":"Работа за рулём, обслуживание автомобиля и поездки по региону."},
	{"id":"paramedic","name":"Фельдшер","min_age":22,"skills":{"medicine":12,"social":5},"life":"Работа в скорой помощи и оказание помощи в экстренных ситуациях."}
]
const CHILDHOODS := [
	{"id":"workshop","text":"В детстве часто помогал семье в мастерской.","skills":{"mechanics":3}},
	{"id":"village","text":"Детство в деревне, помощь по хозяйству и ремонт построек.","skills":{"construction":3,"cooking":2}},
	{"id":"kitchen","text":"В семье было принято готовить вместе.","skills":{"cooking":3}},
	{"id":"sport","text":"Много времени в детстве занимали спортивные секции.","skills":{"melee":2}},
	{"id":"books","text":"Школьные годы прошли за книгами и учебными проектами.","skills":{}},
	{"id":"community","text":"Большая семья и постоянное общение со сверстниками.","skills":{"social":3}},
	{"id":"first_aid","text":"В юности посещал кружок первой помощи.","skills":{"medicine":3}},
	{"id":"outdoors","text":"Семейные походы и жизнь на природе.","skills":{"construction":2,"cooking":1}}
]
const MALE_NAMES := ["Алексей","Виктор","Максим","Дмитрий","Сергей","Илья","Андрей","Олег","Павел","Никита","Иван","Роман"]
const FEMALE_NAMES := ["Елена","Ирина","Анна","Мария","Ольга","Наталья","Татьяна","Софья","Вера","Дарья","Алина","Юлия"]
const SURNAMES := ["Волков","Морозов","Соколов","Орлов","Кузнецов","Белов","Лебедев","Ковалёв","Иванов","Петров","Смирнов","Васильев"]

static func profession(id: String) -> Dictionary:
	for entry in PROFESSIONS:
		if entry["id"] == id:
			return entry.duplicate(true)
	return {}

static func childhood(id: String) -> Dictionary:
	for entry in CHILDHOODS:
		if entry["id"] == id:
			return entry.duplicate(true)
	return {}
