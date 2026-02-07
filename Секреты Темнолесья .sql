/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * 
 * 
 * Автор: Темираев Герман
 * Дата: 21.12.2025
*/


-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков

-- 1.1. Доля платящих пользователей по всем данным:
SELECT count(*) AS count_users
	,(SELECT count(*) FROM fantasy.users WHERE payer = 1) AS count_payer1 --находим кол_во платящих игроков
	,round((SELECT count(*) FROM fantasy.users WHERE payer = 1)::numeric/count(*),2) AS dol_payer1-- доля платящих игроков
FROM fantasy.users 


-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
SELECT r.race -- раса
	,sum(u.payer) AS count_race_payer1 --кол-во платящих игроков данной расы
	,count(*) AS count_all -- кол-во всех игроков данной расы
	,ROUND(SUM(u.payer)::numeric / COUNT(*), 2) AS conversion_rate -- доля платящих игрок от всех
FROM fantasy.users AS u 
JOIN fantasy.race AS r ON u.race_id=r.race_id
GROUP BY r.race

-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
SELECT count(e.amount) AS count_amount --общее кол-во покупок
	,sum(e.amount) AS sum -- сумма всех покупок
	,min(e.amount) AS min_amount -- минимальная стоимость
	,max(e.amount) AS max_amount -- максимальная стоимость
	,round(avg(e.amount)::numeric,2)AS avg_amount -- средняя покупка
	,PERCENTILE_DISC(0.5) WITHIN GROUP(ORDER BY amount) AS mediana -- медиана покупок
	,stddev(e.amount) AS stand_dev -- стандартное отклонение
FROM fantasy.users AS u
JOIN fantasy.events AS e ON u.id = e.id
WHERE u.payer=1 

-- 2.2: Аномальные нулевые покупки:
SELECT count(e.amount)FILTER(WHERE e.amount = 0) AS count_amount-- кол_во покупок который=0	
	,round(count(e.amount)FILTER(WHERE e.amount = 0)/count(e.amount)::NUMERIC,10) AS dol_count_amount -- доля покупок которые равно 0 от всех покупок 
FROM fantasy.users AS u
JOIN fantasy.events AS e ON u.id = e.id

-- 2.3: Популярные эпические предметы:
SELECT game_items,count(e.amount) AS count_absolut
	,count(e.amount)/sum(count(e.amount))over() AS dol_count --доля продаж предмета от общего количества
	,COUNT(e.amount)::numeric / (SELECT count(*) FROM fantasy.users) AS dol_count --доля продаж отвех покупок
FROM fantasy.items AS i 
JOIN fantasy.events AS e ON i.item_code=e.item_code 
JOIN fantasy.users AS u ON e.id=u.id 
WHERE u.payer=1 AND e.amount <>0
GROUP BY game_items 
ORDER BY count_absolut desc

-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
SELECT r.race
	,count(DISTINCT u.id),
    COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1) AS paying_players_by_race,
    ROUND( COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1)::numeric / COUNT(DISTINCT u.id), 2) AS payer_share,
    ROUND(COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1 AND e.amount > 0)::numeric / 
          NULLIF(COUNT(DISTINCT u.id) FILTER (WHERE e.amount > 0), 0), 2) AS paying_share_among_buyers,
    ROUND(COUNT(e.id) FILTER (WHERE e.amount > 0)::numeric / 
          NULLIF(COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1), 0), 2) AS avg_purchases_per_payer,--Среднее количество покупок на одного платящего игрока
    ROUND(AVG(e.amount) FILTER (WHERE e.amount > 0)::numeric, 2) AS avg_purchase_price,--Средняя стоимость одной покупки (Средний чек)
    ROUND(SUM(e.amount) FILTER (WHERE e.amount > 0)::numeric / 
          NULLIF(COUNT(DISTINCT u.id) FILTER (WHERE u.payer = 1), 0), 2) AS avg_total_revenue_per_payer--Средняя суммарная стоимость всех покупок на одного платящего игрока (ARPPU)
FROM fantasy.race AS r 
JOIN fantasy.users AS u ON r.race_id=u.race_id
LEFT JOIN fantasy.events AS e ON u.id = e.id
GROUP BY r.race

