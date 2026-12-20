SELECT *
FROM brighttv.viewership_analytics.user_profiles_raw
LIMIT 20;


SELECT *
FROM brighttv.viewership_analytics.viewership_raw
LIMIT 20;

-- Check user profiles table structure
DESCRIBE TABLE brighttv.viewership_analytics.user_profiles_raw;

-- Check viewership table structure
DESCRIBE TABLE brighttv.viewership_analytics.viewership_raw;

-- Count total user profile records
SELECT COUNT(*) AS total_user_records
FROM brighttv.viewership_analytics.user_profiles_raw;


-- Count total viewing sessions
SELECT COUNT(*) AS total_viewing_sessions
FROM brighttv.viewership_analytics.viewership_raw;

-- Count unique registered user IDs
SELECT COUNT(DISTINCT UserID) AS unique_users
FROM brighttv.viewership_analytics.user_profiles_raw;


-- Check for duplicate user IDs
SELECT
    UserID,
    COUNT(*) AS record_count
FROM brighttv.viewership_analytics.user_profiles_raw
GROUP BY UserID
HAVING COUNT(*) > 1;

-- Investigate mismatched user IDs
SELECT
    COUNT(*) AS total_records,
    COUNT_IF(UserID0 = userid4) AS matching_ids,
    COUNT_IF(UserID0 <> userid4) AS mismatching_ids,
    COUNT_IF(UserID0 IS NULL OR userid4 IS NULL) AS missing_ids
FROM brighttv.viewership_analytics.viewership_raw;

-- Check NULL values in user profiles
SELECT
    COUNT_IF(UserID IS NULL) AS missing_user_id,
    COUNT_IF(Age IS NULL) AS missing_age,
    COUNT_IF(Gender IS NULL) AS missing_gender,
    COUNT_IF(Race IS NULL) AS missing_race,
    COUNT_IF(Province IS NULL) AS missing_province
FROM brighttv.viewership_analytics.user_profiles_raw;

-- Check NULL values in viewership
SELECT
    COUNT_IF(UserID0 IS NULL) AS missing_user_id,
    COUNT_IF(userid4 IS NULL) AS missing_user_id4,
    COUNT_IF(Channel2 IS NULL) AS missing_channel,
    COUNT_IF(RecordDate2 IS NULL) AS missing_date,
    COUNT_IF(`Duration 2` IS NULL) AS missing_duration
FROM brighttv.viewership_analytics.viewership_raw;

-- Check minimum and maximum ages
SELECT
    MIN(Age) AS minimum_age,
    MAX(Age) AS maximum_age,
    COUNT_IF(Age <= 0 OR Age > 120) AS invalid_ages
FROM brighttv.viewership_analytics.user_profiles_raw;

-- Compare user IDs against user profiles
WITH profiles AS (
    SELECT DISTINCT UserID
    FROM brighttv.viewership_analytics.user_profiles_raw
    WHERE UserID IS NOT NULL)

SELECT
    COUNT(*) AS total_sessions,
    COUNT(p1.UserID) AS userid0_matches,
    COUNT(p2.UserID) AS userid4_matches,
    COUNT_IF(v.UserID0 <> v.userid4) AS mismatched_ids
FROM brighttv.viewership_analytics.viewership_raw v
LEFT JOIN profiles p1
    ON v.UserID0 = p1.UserID
LEFT JOIN profiles p2
    ON v.userid4 = p2.UserID;

SET TIME ZONE 'UTC';

-- Convert UTC to South African time
SELECT
    RecordDate2 AS utc_time,
    FROM_UTC_TIMESTAMP(
        RecordDate2,
        'Africa/Johannesburg'
    ) AS sa_time
FROM brighttv.viewership_analytics.viewership_raw
LIMIT 20;

-- Convert viewing duration into minutes
SELECT
    `Duration 2` AS original_duration,

    ROUND(
        TIMESTAMPDIFF(
            SECOND,
            TIMESTAMP '1899-12-31 00:00:00',
            `Duration 2`
        ) / 60.0, 2
    ) AS duration_minutes

FROM brighttv.viewership_analytics.viewership_raw
LIMIT 20;


-- Check minimum, maximum and invalid durations
WITH durations AS (
    SELECT
        TIMESTAMPDIFF(
            SECOND,
            TIMESTAMP '1899-12-31 00:00:00',
            `Duration 2`
        ) / 60.0 AS duration_minutes
    FROM brighttv.viewership_analytics.viewership_raw
)

SELECT
    MIN(duration_minutes) AS minimum_duration,
    MAX(duration_minutes) AS maximum_duration,
    ROUND(AVG(duration_minutes), 2) AS average_duration,
    COUNT_IF(duration_minutes <= 0) AS invalid_durations,
    COUNT_IF(duration_minutes > 1440) AS over_24_hours
FROM durations;

-- Check minimum, maximum and invalid durations
WITH durations AS (
    SELECT
        TIMESTAMPDIFF(
            SECOND,
            TIMESTAMP '1899-12-31 00:00:00',
            `Duration 2`
) / 60.0 AS duration_minutes
    FROM brighttv.viewership_analytics.viewership_raw)

SELECT
    MIN(duration_minutes) AS minimum_duration,
    MAX(duration_minutes) AS maximum_duration,
    ROUND(AVG(duration_minutes), 2) AS average_duration,
    COUNT_IF(duration_minutes <= 0) AS invalid_durations,
    COUNT_IF(duration_minutes > 1440) AS over_24_hours
FROM durations;

-- Create cleaned user profiles table
CREATE OR REPLACE TABLE
brighttv.viewership_analytics.user_profiles_clean AS

SELECT
    UserID AS user_id,
    INITCAP(TRIM(Gender)) AS gender,
    INITCAP(TRIM(Race)) AS race,

    CASE
        WHEN Age <= 0 OR Age > 120 THEN NULL
        ELSE Age
    END AS age,

    INITCAP(TRIM(Province)) AS province,

    CASE
        WHEN Age IS NULL OR Age <= 0 OR Age > 120
            THEN 'Unknown'
        WHEN Age < 18 THEN 'Under 18'
        WHEN Age BETWEEN 18 AND 24 THEN '18-24'
        WHEN Age BETWEEN 25 AND 34 THEN '25-34'
        WHEN Age BETWEEN 35 AND 44 THEN '35-44'
        WHEN Age BETWEEN 45 AND 54 THEN '45-54'
        WHEN Age BETWEEN 55 AND 64 THEN '55-64'
        ELSE '65+'
    END AS age_group

FROM brighttv.viewership_analytics.user_profiles_raw;

-- Preview cleaned user profiles
SELECT *
FROM brighttv.viewership_analytics.user_profiles_clean
LIMIT 20;

-- Verify cleaned user profiles
SELECT
    COUNT(*) AS total_users,
    COUNT(DISTINCT user_id) AS unique_users,
    COUNT_IF(age_group = 'Unknown') AS unknown_age
FROM brighttv.viewership_analytics.user_profiles_clean;

SET TIME ZONE 'UTC';

-- 7.9 Create cleaned viewership table
CREATE OR REPLACE TABLE
brighttv.viewership_analytics.viewership_clean AS
WITH cleaned_data AS (
    SELECT
        UserID0 AS original_user_id,
        userid4 AS alternative_user_id,
        CASE
            WHEN UserID0 = userid4 THEN UserID0
            ELSE NULL
        END AS user_id,
        TRIM(Channel2) AS channel,
        CAST(FROM_UTC_TIMESTAMP(
                RecordDate2,
                'Africa/Johannesburg'
            ) AS TIMESTAMP_NTZ) AS viewing_datetime,
        TIMESTAMPDIFF(SECOND,
            TIMESTAMP '1899-12-31 00:00:00',
            `Duration 2`) AS duration_seconds,
        CASE
            WHEN UserID0 = userid4 THEN 'Matching'
            ELSE 'Mismatched'
        END AS id_status
FROM brighttv.viewership_analytics.viewership_raw)
SELECT *,
    CAST(viewing_datetime AS DATE) AS viewing_date,
    YEAR(viewing_datetime) AS viewing_year,
    DATE_FORMAT(viewing_datetime, 'MMMM')
        AS viewing_month,
    MONTH(viewing_datetime) AS month_number,
    DATE_FORMAT(viewing_datetime, 'EEEE')
        AS day_of_week,
    WEEKDAY(viewing_datetime) + 1 AS day_number,
    HOUR(viewing_datetime) AS viewing_hour,
    CASE
        WHEN HOUR(viewing_datetime) BETWEEN 6 AND 11
            THEN 'Morning'
        WHEN HOUR(viewing_datetime) BETWEEN 12 AND 17
            THEN 'Afternoon'
        WHEN HOUR(viewing_datetime) BETWEEN 18 AND 23
            THEN 'Evening'
        ELSE 'Night'
    END AS time_period,
    CASE
        WHEN DAYOFWEEK(viewing_datetime) IN (1, 7)
            THEN 'Weekend'
        ELSE 'Weekday'
    END AS day_type,
    duration_seconds / 60.0 AS duration_minutes,
    duration_seconds / 3600.0 AS duration_hours,
    CASE
        WHEN duration_seconds > 0
            THEN 'Positive Duration'
        WHEN duration_seconds = 0
            THEN 'Zero Duration'
        ELSE 'Invalid Duration'
    END AS session_status
FROM cleaned_data;

-- 7.10 Preview cleaned viewership table
SELECT *
FROM brighttv.viewership_analytics.viewership_clean
LIMIT 20;

-- 7.11 Validate cleaned viewership data
SELECT
    COUNT(*) AS total_sessions,
    COUNT_IF(id_status = 'Matching') AS matching_ids,
    COUNT_IF(id_status = 'Mismatched') AS mismatched_ids,
    COUNT_IF(session_status = 'Positive Duration') AS positive_sessions,
    COUNT_IF(session_status = 'Zero Duration') AS zero_duration_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(AVG(duration_minutes), 2) AS average_duration_minutes
FROM brighttv.viewership_analytics.viewership_clean;

-- 8.1 Join user profiles and viewership
CREATE OR REPLACE TABLE
brighttv.viewership_analytics.brighttv_analysis AS
SELECT v.*,
    COALESCE(u.gender, 'Unknown') AS gender,
    u.age,
    COALESCE(u.age_group, 'Unknown') AS age_group,
    COALESCE(u.province, 'Unknown') AS province
FROM brighttv.viewership_analytics.viewership_clean v
LEFT JOIN
brighttv.viewership_analytics.user_profiles_clean u
ON v.user_id = u.user_id;

-- 8.2 Preview combined analytical dataset
SELECT *
FROM brighttv.viewership_analytics.brighttv_analysis
LIMIT 20;

-- 8.3 Validate joined dataset
SELECT
    COUNT(*) AS total_sessions,
    COUNT(DISTINCT user_id) AS identifiable_viewers,
    COUNT_IF(user_id IS NULL) AS unidentified_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis;

-- 9.1 Calculate BrightTV KPIs
SELECT
    (SELECT COUNT(*)
     FROM brighttv.viewership_analytics.user_profiles_clean) AS total_registered_users,
    COUNT(DISTINCT
    CASE 
    WHEN duration_seconds > 0 THEN user_id
    END) AS identifiable_active_viewers,
    COUNT(*) AS total_sessions,
    COUNT_IF(duration_seconds > 0) AS positive_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(AVG(duration_minutes), 2) AS average_session_minutes,
    COUNT(DISTINCT channel) AS total_channels
FROM brighttv.viewership_analytics.brighttv_analysis;

-- 9.2 Monthly viewing trends
SELECT
    viewing_year,
    month_number,
    viewing_month,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2)
        AS total_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY viewing_year, month_number, viewing_month
ORDER BY viewing_year, month_number;

-- 9.3 Consumption by day of the week
SELECT
    day_number,
    day_of_week,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(SUM(duration_hours) /
    COUNT(DISTINCT viewing_date), 2) AS avg_hours_per_observed_day
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY day_number, day_of_week
ORDER BY day_number;

-- 9.4 Top 10 most-watched channels
SELECT
    channel,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY channel
ORDER BY total_viewing_hours DESC
LIMIT 10;

-- 9.5 Consumption by time period
SELECT
    time_period,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY time_period
ORDER BY total_viewing_hours DESC;

-- 9.6 Registered users by gender
SELECT
    gender,
    COUNT(*) AS total_users,
    ROUND(
        COUNT(*) * 100.0 /
        SUM(COUNT(*)) OVER (), 2) AS percentage
FROM brighttv.viewership_analytics.user_profiles_clean
GROUP BY gender
ORDER BY total_users DESC;

-- 9.7 Registered users by age group
SELECT
    age_group,
    COUNT(*) AS total_users
FROM brighttv.viewership_analytics.user_profiles_clean
GROUP BY age_group
ORDER BY total_users DESC;

-- 9.8 Registered users by province
SELECT
    province,
    COUNT(*) AS total_users
FROM brighttv.viewership_analytics.user_profiles_clean
GROUP BY province
ORDER BY total_users DESC;

-- 9.9 Viewing consumption by gender
SELECT
    gender,
    COUNT(DISTINCT user_id) AS total_viewers,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(AVG(duration_minutes), 2) AS average_session_minutes
FROM brighttv.viewership_analytics.brighttv_analysis
WHERE id_status = 'Matching'
GROUP BY gender
ORDER BY total_viewing_hours DESC;

-- 9.10 Viewing consumption by age group
SELECT
    age_group,
    COUNT(DISTINCT user_id) AS total_viewers,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(AVG(duration_minutes), 2) AS average_session_minutes
FROM brighttv.viewership_analytics.brighttv_analysis
WHERE id_status = 'Matching'
GROUP BY age_group
ORDER BY total_viewing_hours DESC;

-- 9.11 Viewing consumption by province
SELECT
    province,
    COUNT(DISTINCT user_id) AS total_viewers,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(AVG(duration_minutes), 2) AS average_session_minutes
FROM brighttv.viewership_analytics.brighttv_analysis
WHERE id_status = 'Matching'
GROUP BY province
ORDER BY total_viewing_hours DESC;

-- 9.12 Weekday versus weekend consumption
SELECT
    day_type,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    COUNT(DISTINCT viewing_date)AS observed_days,
    ROUND(SUM(duration_hours) / COUNT(DISTINCT viewing_date), 2) AS average_daily_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY day_type
ORDER BY average_daily_viewing_hours DESC;

-- 9.13 Consumption by hour
SELECT
    viewing_hour,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY viewing_hour
ORDER BY viewing_hour;

-- 9.14 Identify two lowest consumption weekdays
SELECT
    day_of_week,
    COUNT(*) AS total_sessions,
    ROUND(SUM(duration_hours), 2) AS total_viewing_hours,
    ROUND(SUM(duration_hours) /
    COUNT(DISTINCT viewing_date), 2) AS average_daily_viewing_hours
FROM brighttv.viewership_analytics.brighttv_analysis
GROUP BY day_of_week
ORDER BY average_daily_viewing_hours ASC
LIMIT 2;

-- 9.15 Popular content on low-consumption days
WITH low_days AS (
    SELECT day_of_week
    FROM brighttv.viewership_analytics.brighttv_analysis
    GROUP BY day_of_week
    ORDER BY
        SUM(duration_hours) /
        COUNT(DISTINCT viewing_date) ASC
    LIMIT 2),
channel_consumption AS (
    SELECT
        day_of_week,
        channel,
        COUNT(*) AS total_sessions,
        SUM(duration_hours) AS total_viewing_hours
    FROM brighttv.viewership_analytics.brighttv_analysis
    WHERE day_of_week IN (
        SELECT day_of_week FROM low_days)
    GROUP BY day_of_week, channel),ranked_channels AS (
    SELECT *,
        ROW_NUMBER() OVER (PARTITION BY day_of_week ORDER BY total_viewing_hours DESC) AS channel_rank
    FROM channel_consumption)
SELECT
    day_of_week,
    channel,
    total_sessions,
    ROUND(total_viewing_hours, 2)
        AS total_viewing_hours,channel_rank
FROM ranked_channels
WHERE channel_rank <= 5
ORDER BY day_of_week, channel_rank;

-- 9.16 User engagement rate
WITH registered AS (

    SELECT COUNT(*) AS total_users
    FROM brighttv.viewership_analytics.user_profiles_clean),active AS (
    SELECT
        COUNT(DISTINCT user_id) AS active_users
    FROM brighttv.viewership_analytics.brighttv_analysis
    WHERE duration_seconds > 0
    AND id_status = 'Matching')
SELECT
    total_users,
    active_users,
    total_users - active_users AS users_without_confirmed_activity,
    ROUND(active_users * 100.0 / total_users, 2) AS engagement_rate
FROM registered
CROSS JOIN active;




