#ifndef IMHOTEP_CORE_H
#define IMHOTEP_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ImhotepEngine ImhotepEngine;

/**
 * Create a new transliteration engine instance.
 *
 * @param data_dir  Path to directory containing bundled lexicon files (egyptian_franco.tsv,
 *                  arabic_freq.tsv, english_common.txt). If NULL or missing, built-in fallback
 *                  lexicons are still loaded.
 * @param user_dir  Path to writable directory for local user learning persistence
 *                  (e.g., ~/Library/Application Support/ImhotepFrancoArab). May be NULL.
 */
ImhotepEngine* imhotep_engine_new(const char* data_dir, const char* user_dir);

/**
 * Free an engine instance created by imhotep_engine_new.
 */
void imhotep_engine_free(ImhotepEngine* engine);

/**
 * Compute ranked Arabic transliteration candidates for a Franco-Arab input token.
 *
 * Returns a newly allocated UTF-8 JSON string of the form:
 * {
 *   "input": "ezayak",
 *   "is_english": false,
 *   "candidates": [
 *     {"text": "إزيك", "score": 98.5, "source": "direct"}
 *   ]
 * }
 *
 * Caller MUST free the returned string with imhotep_string_free().
 */
char* imhotep_engine_suggest(const ImhotepEngine* engine, const char* input, size_t max_results);

/**
 * Record a user's selected Arabic candidate for a Franco input token so future
 * suggestions rank it higher locally.
 */
void imhotep_engine_record_choice(ImhotepEngine* engine, const char* franco, const char* arabic);

/**
 * Reset all locally learned user preferences.
 */
void imhotep_engine_clear_learning(ImhotepEngine* engine);

/**
 * Add or update a user custom Franco -> Arabic character or word mapping (e.g. "8" -> "ق" or "8" -> "غ").
 */
void imhotep_engine_set_custom_mapping(ImhotepEngine* engine, const char* franco, const char* arabic);

/**
 * Remove a user custom mapping by Franco key.
 */
void imhotep_engine_remove_custom_mapping(ImhotepEngine* engine, const char* franco);

/**
 * Return all user custom mappings as a JSON object string (e.g. {"8":"ق"}).
 * Caller MUST free the returned string with imhotep_string_free().
 */
char* imhotep_engine_get_custom_mappings(const ImhotepEngine* engine);

/**
 * Free a string returned by imhotep_engine_suggest or imhotep_engine_get_custom_mappings.
 */
void imhotep_string_free(char* ptr);

#ifdef __cplusplus
}
#endif

#endif /* IMHOTEP_CORE_H */
