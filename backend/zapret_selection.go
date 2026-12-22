package main

import (
	"context"
	"fmt"
	"os"
	"slices"
	"time"
)

type strategyScore struct {
	Name   string
	Sites  int
	Passed int
	Median int64
}

func scoreStrategy(name string, results []CheckResult) strategyScore {
	sites := map[string]bool{}
	var times []int64
	for _, r := range results {
		if r.State != "ok" || r.Check == "Ping" || r.status < 200 || r.status >= 400 || r.host == "" {
			continue
		}
		sites[r.host] = true
		times = append(times, r.Millis)
	}
	score := strategyScore{Name: name, Sites: len(sites), Passed: len(times)}
	if len(times) > 0 {
		slices.Sort(times)
		score.Median = (times[(len(times)-1)/2] + times[len(times)/2]) / 2
	}
	return score
}

func (s strategyScore) betterThan(best strategyScore, preferred string) bool {
	if s.Sites != best.Sites {
		return s.Sites > best.Sites
	}
	if s.Passed != best.Passed {
		return s.Passed > best.Passed
	}
	if s.Median != best.Median {
		return s.Median < best.Median
	}
	return s.Sites > 0 && s.Name == preferred && best.Name != preferred
}

func (z *Zapret) startForCheck(ctx context.Context, folder, strategy string) error {
	if err := ctx.Err(); err != nil {
		return err
	}
	if err := z.start(folder, strategy, true); err != nil {
		return err
	}
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-time.After(800 * time.Millisecond):
	}
	if !z.running() {
		return fmt.Errorf("Процесс zapret завершился")
	}
	return nil
}

func (z *Zapret) saveWinner(ctx context.Context, folder string, best strategyScore, wasRunning bool) error {
	if best.Sites == 0 {
		return fmt.Errorf("Нет доступных сайтов")
	}
	if _, err := parseZapretStrategy(folder, best.Name); err != nil {
		return err
	}
	z.mu.Lock()
	defer z.mu.Unlock()
	a := z.app
	a.settingsMu.Lock()
	defer a.settingsMu.Unlock()
	if err := ctx.Err(); err != nil {
		return err
	}
	if z.effectiveFolderLocked(a.settings.ZapretFolder) != folder {
		return fmt.Errorf("Папка zapret изменилась во время проверки")
	}
	if wasRunning && (z.cmd == nil || z.strategy != best.Name) {
		return fmt.Errorf("Не удалось запустить выбранную стратегию")
	}
	next := a.settings
	next.ZapretStrategy = best.Name
	if err := a.saveSettingsLocked(next); err != nil {
		return fmt.Errorf("Не удалось сохранить стратегию: %w", err)
	}
	z.strategy = best.Name
	z.lastError = ""
	z.job.Winner = best.Name
	z.job.Message = fmt.Sprintf("Лучший результат — %s · сайтов %d · запросов %d · медиана %d мс", best.Name, best.Sites, best.Passed, best.Median)
	return nil
}

func (z *Zapret) finishSweep(ctx context.Context, folder, testFolder, previous string, wasRunning bool, best strategyScore, err error) error {
	if e := z.stopProcess(); e != nil {
		return e
	}
	if testFolder != "" && testFolder != folder {
		os.RemoveAll(testFolder)
	}
	if err == nil {
		err = ctx.Err()
	}
	if err == nil && best.Name != "" {
		if wasRunning {
			z.message("Применяем " + best.Name)
			err = z.startForCheck(ctx, folder, best.Name)
		}
		if err == nil {
			err = z.saveWinner(ctx, folder, best, wasRunning)
		}
		if err == nil {
			return nil
		}
		if e := z.stopProcess(); e != nil {
			return e
		}
	}
	if wasRunning {
		if e := z.start(folder, previous, true); e != nil {
			return fmt.Errorf("Не удалось восстановить стратегию %s: %w", previous, e)
		}
	} else {
		z.mu.Lock()
		z.strategy = previous
		z.mu.Unlock()
	}
	return err
}
