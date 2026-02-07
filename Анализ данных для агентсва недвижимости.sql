/* Проект первого модуля: анализ данных для агентства недвижимости
 * Часть 2. Решаем ad hoc задачи
 *
 * Автор:Temiraev German
 * Дата:14.01.2026
*/


-- Задача 1: Время активности объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT	
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY days_exposition) AS max_day,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_DISC(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.advertisement a
    JOIN real_estate.flats f ON a.id=f.id
),
-- Найдём id объявлений, которые не содержат выбросы, также оставим пропущенные данные:
filtered_id AS(
    SELECT f.id
    FROM real_estate.advertisement a
    JOIN real_estate.flats f ON a.id=f.id
    WHERE 
    (days_exposition <= (SELECT max_day FROM limits) OR days_exposition IS NULL)
    -- Остальные параметры проверяем всегда (с учетом NULL там, где это допустимо)
    AND total_area < (SELECT total_area_limit FROM limits)
    AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
    AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
    AND (
        (ceiling_height < (SELECT ceiling_height_limit_h FROM limits) 
         AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) 
        OR ceiling_height IS NULL
    )
    ),
-- Продолжите запрос здесь
-- Используйте id объявлений (СТЕ filtered_id), которые не содержат выбросы при анализе данных
t1 AS (
SELECT 
	CASE 
		WHEN c.city='Санкт-Петербург' THEN 'Санкт-Петербург'
		ELSE 'ЛенОбл'
	END AS region,
	CASE 
		WHEN a.days_exposition>0 AND days_exposition<=30 
			THEN '1-30 days'
		WHEN a.days_exposition>=31 AND days_exposition<=90 
			THEN '31-90 days'
		WHEN a.days_exposition>91 AND days_exposition<=180 
			THEN '91-180 days'
		WHEN a.days_exposition>=181
			THEN '181+ days'
		ELSE 'non category'
	END AS exposition_category,
	a.last_price,
    f.total_area,
    f.ceiling_height,
    f.rooms,
    f.floor,
    t.type,
    f.balcony
FROM real_estate.advertisement a 
JOIN real_estate.flats f ON a.id=f.id
JOIN real_estate.city c ON f.city_id=c.city_id
LEFT JOIN real_estate.type t ON f.type_id = t.type_id
WHERE f.id IN (SELECT * FROM filtered_id) 
	AND t.type ='город' 
	AND EXTRACT(YEAR FROM a.first_day_exposition) BETWEEN 2015 AND 2018
),
aggregated_stats AS (
	SELECT region,exposition_category,count(*)AS total_ads, --количество 
	round(avg(last_price/total_area)::numeric,2) AS avg_price_per_meter, --средняя стоимотсь м2
	round(avg(total_area)::numeric,2) AS avg_total_area,--средняя площадь
	round(avg(ceiling_height)::numeric,2) AS avg_ceiling_height,-- средняя высота потолков
	round(avg(rooms)::NUMERIC,2) AS avg_rooms, --среднее число комнат
	ceil(avg(floor)) AS avg_floor, --средний этаж
	round(avg(balcony)::numeric) AS avg_balcony
FROM t1  
GROUP BY region, exposition_category
)
SELECT 
    region,
    exposition_category,
    total_ads,
    ROUND((total_ads * 100.0 / SUM(total_ads) OVER(PARTITION BY region))::numeric, 2) AS ads_share_in_region_percent,
    avg_price_per_meter,
    avg_total_area,
    avg_ceiling_height,
    avg_rooms,
    avg_floor,
    avg_balcony
FROM aggregated_stats
ORDER BY region, exposition_category







	
-- Задача 2: Сезонность объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT	
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY days_exposition) AS max_day,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_DISC(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.advertisement a
    JOIN real_estate.flats f ON a.id = f.id
),
-- Исключаем выбросы (оставляем только те, что прошли по всем лимитам или имеют NULL в некритичных местах)
filtered_id AS (
    SELECT f.id	
    FROM real_estate.advertisement a
    JOIN real_estate.flats f ON a.id = f.id
    WHERE 
    (days_exposition <= (SELECT max_day FROM limits) OR days_exposition IS NULL)
    -- Остальные параметры проверяем всегда (с учетом NULL там, где это допустимо)
    AND total_area < (SELECT total_area_limit FROM limits)
    AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
    AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
    AND (
        (ceiling_height < (SELECT ceiling_height_limit_h FROM limits) 
         AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) 
        OR ceiling_height IS NULL
    )
),
raw_data AS (
    SELECT 
        EXTRACT(MONTH FROM first_day_exposition) AS month_pub,
        EXTRACT(MONTH FROM (first_day_exposition + days_exposition * INTERVAL '1 day')) AS month_exp,
        a.last_price / f.total_area AS price_per_meter,
        f.total_area
    FROM real_estate.advertisement a
    JOIN real_estate.flats f ON a.id = f.id
    JOIN real_estate.city c ON f.city_id = c.city_id
    LEFT JOIN real_estate.type t ON f.type_id = t.type_id
    -- Соединяем с отфильтрованными ID
    INNER JOIN filtered_id fid ON a.id = fid.id
    WHERE 
        EXTRACT(YEAR FROM first_day_exposition) BETWEEN 2015 AND 2018
        AND t.type = 'город'
),
pub_stats AS (
    SELECT 
        month_pub AS month_number,
        'publication' AS period_type,
        COUNT(*) AS ads_count,
        ROUND(AVG(price_per_meter)::numeric, 2) AS avg_meter_price,
        ROUND(AVG(total_area)::numeric, 2) AS avg_area
    FROM raw_data
    GROUP BY month_pub
),
exp_stats AS (
    SELECT 
        month_exp AS month_number,
        'exposition_end' AS period_type,
        COUNT(*) AS ads_count,
        ROUND(AVG(price_per_meter)::numeric, 2) AS avg_meter_price,
        ROUND(AVG(total_area)::numeric, 2) AS avg_area
    FROM raw_data
    GROUP BY month_exp
)
SELECT * FROM pub_stats
UNION ALL
SELECT * FROM exp_stats
ORDER BY period_type, month_number;



-- Продолжите запрос здесь
-- Используйте id объявлений (СТЕ filtered_id), которые не содержат выбросы при анализе данных
