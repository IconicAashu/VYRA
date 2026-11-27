package com.vyra.music.ui.viewmodel

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.vyra.music.core.model.GenreSummary
import com.vyra.music.core.model.UiState
import com.vyra.music.data.local.OfflineSearchBundle
import com.vyra.music.data.repository.VyraMusicRepository
import com.vyra.music.ui.screens.search.SearchFilter
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import javax.inject.Inject

@OptIn(FlowPreview::class)
@HiltViewModel
class SearchViewModel @Inject constructor(
    private val repository: VyraMusicRepository
) : ViewModel() {

    private val _query = MutableStateFlow("")
    val query: StateFlow<String> = _query.asStateFlow()

    private val _selectedFilter = MutableStateFlow(SearchFilter.ALL)
    val selectedFilter: StateFlow<SearchFilter> = _selectedFilter.asStateFlow()

    private val _resultsState = MutableStateFlow<UiState<OfflineSearchBundle>>(
        UiState.Success(OfflineSearchBundle())
    )
    val resultsState: StateFlow<UiState<OfflineSearchBundle>> = _resultsState.asStateFlow()

    val recentSearches: StateFlow<List<String>> = repository.observeSearchHistory()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val browseGenres: StateFlow<List<GenreSummary>> = repository.observeGenres()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    private var activeSearchJob: Job? = null

    init {
        viewModelScope.launch {
            _query
                .debounce(150L)
                .distinctUntilChanged()
                .collectLatest { q ->
                    if (q.isBlank()) {
                        _resultsState.value = UiState.Success(OfflineSearchBundle())
                    } else {
                        performSearch(q.trim(), saveHistory = false)
                    }
                }
        }
    }

    fun onQueryChange(newQuery: String) {
        _query.value = newQuery
    }

    fun onSearchSubmit() {
        val trimmed = _query.value.trim()
        if (trimmed.isNotEmpty()) {
            performSearch(trimmed, saveHistory = true)
        }
    }

    fun onRecentQueryClick(recent: String) {
        _query.value = recent
        performSearch(recent, saveHistory = true)
    }

    fun onFilterSelected(filter: SearchFilter) {
        _selectedFilter.value = filter
    }

    fun removeRecentSearch(query: String) {
        viewModelScope.launch { repository.removeSearchQuery(query) }
    }

    fun clearRecentSearches() {
        viewModelScope.launch { repository.clearSearchHistory() }
    }

    private fun performSearch(trimmedQuery: String, saveHistory: Boolean) {
        activeSearchJob?.cancel()
        activeSearchJob = viewModelScope.launch {
            if (saveHistory) {
                repository.saveSearchQuery(trimmedQuery)
            }
            val bundle = repository.search(trimmedQuery)
            _resultsState.value = if (bundle.isEmpty) {
                UiState.Empty("No local tracks, artists, albums, playlists, or genres matched \"$trimmedQuery\".")
            } else {
                UiState.Success(bundle)
            }
        }
    }
}
