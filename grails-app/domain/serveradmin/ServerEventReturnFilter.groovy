package serveradmin

/** Global Event Manager returned-file extension exclusions. */
class ServerEventReturnFilter {
    String extensions = 'log,pyc'
    static constraints = { extensions blank: true, maxSize: 2000 }
    static mapping = { table 'server_admin_event_return_filter' }
}
